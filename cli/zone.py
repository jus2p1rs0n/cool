"""每個帳號的專屬環境：自己的瀏覽器資料夾，和別的帳號完全分開。
登入、開課程、查時數都用同一份；網站的登入過期時，靠裡面還在的 Google 登入狀態自動續登。"""
from __future__ import annotations
import re
import time

from . import settings as _cfg
from .paths import LOGIN_URL, profile_path
from .playwright_log import attach_context_logging, open_login_context, playwright_session
from .security import save_netscape_cookies
from .ui import note, status_line

SITE = re.compile(r"(^|\.)coolenglish\.edu\.tw$")
RETRY = 6 * 3600          # 自動續登失敗後，隔這麼久才再自動試，免得每次查時數都開一次瀏覽器
BUSY = 120                # 別的視窗正在續登時，最多等它這麼久（秒）


def read_cookies(path) -> list[dict]:
    """把存下來的 Cookie 檔讀成 Playwright 的格式。"""
    out = []
    for line in path.read_text(encoding="utf-8").splitlines():
        http_only = line.startswith("#HttpOnly_")
        if http_only:
            line = line[len("#HttpOnly_"):]
        elif not line or line.startswith("#"):
            continue
        fields = line.split("\t")
        if len(fields) < 7:
            continue
        domain, _, where, secure, expiry, name, value = fields[:7]
        try:
            expires = int(expiry)
        except ValueError:
            expires = -1
        out.append({"name": name, "value": value, "domain": domain.lstrip("."), "path": where or "/",
                    "secure": secure.upper() == "TRUE", "httpOnly": http_only,
                    "expires": expires if expires > 0 else -1, "sameSite": "Lax"})
    return out


def open_zone(playwright, email: str, show: bool, cookies: list[dict], **opts):
    """打開這個帳號的專屬環境，回傳 (關閉用的物件, context, 是不是專屬環境)。"""
    profile = profile_path(email) if _cfg.get("login.keep_profile") else None
    browser, context, kept = open_login_context(playwright, not show, profile, **opts)
    attach_context_logging(context)
    if kept:
        context.clear_cookies(domain=SITE)      # 以存下來的那份為準，兩份混在一起會認錯登入
    if cookies:
        context.add_cookies(cookies)
    return browser, context, kept


def renew(context, email: str, cookie_path, ask: bool = False) -> bool:
    """網站登入過期了：用環境裡的 Google 登入狀態重新登入，成功就更新存下來的 Cookie。
    ask＝視窗看得到，Google 要驗證時可以等使用者在視窗裡完成。"""
    from .commands.account import _google_stage, _is_logged_in, _open_google, _wait_for_login
    status_line("自動續登", "WORK")
    page = context.new_page()
    ok = False
    try:
        context.clear_cookies(domain=SITE)
        page.goto(LOGIN_URL, wait_until="domcontentloaded", timeout=25_000)
        link = page.locator('a[href*="oauth2/login.php?id=2"]')
        if link.count():
            _open_google(page, context, link.first, email)
            stage = _google_stage(page, email)
            ok = _is_logged_in(page) or (stage == "site" and _wait_for_login(page, 5))
            if not ok and ask:
                page.bring_to_front()
                note("NOTICE", "Google 要你再確認一次，請在瀏覽器視窗完成登入，完成後會自動繼續")
                ok = _wait_for_login(page)
        if ok:
            save_netscape_cookies([c for c in context.cookies() if SITE.search(c["domain"].lstrip("."))], cookie_path)
            from .accounts import AccountManager
            AccountManager().mark_login(email)      # 桌面程式看到登入時間變新，才會收下這份新的 Cookie
    except Exception as exc:
        ok = False
        note("WARN", f"自動續登沒有完成：{str(exc).splitlines()[0][:120]}")
    finally:
        try:
            if len(context.pages) > 1:          # 專屬環境關掉最後一頁，整個瀏覽器會跟著關
                page.close()
        except Exception:
            pass
    status_line("自動續登", "OK" if ok else "FAILED")
    return ok


def _failed_mark(email: str):
    return profile_path(email) / "renew-failed"


def _claim(email: str) -> bool:
    """登記「正在續登」。已經有別的視窗在續登就回傳 False；太舊的登記是意外中斷留下的，直接接手。"""
    mark = profile_path(email) / "renewing"
    for _ in range(2):
        try:
            mark.open("x").close()
            return True
        except FileExistsError:
            try:
                if time.time() - mark.stat().st_mtime < BUSY:
                    return False
                mark.unlink(missing_ok=True)
            except OSError:
                pass
        except OSError:
            return True
    return False


def _release(email: str) -> None:
    try:
        (profile_path(email) / "renewing").unlink(missing_ok=True)
    except OSError:
        pass


def _stamp(path) -> int:
    try:
        return path.stat().st_mtime_ns
    except OSError:
        return 0


def _wait_for_other(email: str, cookie_path, before: int) -> bool:
    """別的視窗正在續登同一個帳號：等它做完，直接用它拿到的 Cookie。"""
    note("INFO", "另一個視窗正在續登這個帳號，等它完成就接著用")
    mark, until = profile_path(email) / "renewing", time.monotonic() + BUSY
    while mark.exists() and time.monotonic() < until:
        time.sleep(0.5)
    if _stamp(cookie_path) != before:
        return True
    note("WARN", "另一個視窗沒有續登成功")
    return False


def renew_quietly(email: str, cookie_path) -> bool:
    """不開視窗續登一次，給查時數、檢查連結用。沒有專屬環境，或剛失敗過就不試。"""
    if not _cfg.get("login.keep_profile") or not profile_path(email).is_dir():
        return False
    mark = _failed_mark(email)
    try:
        failed = mark.stat().st_mtime
        if time.time() - failed < RETRY and cookie_path.stat().st_mtime < failed:
            note("INFO", "不久前自動續登沒有成功，這次先不試")
            return False
    except OSError:
        pass
    before = _stamp(cookie_path)
    if not _claim(email):
        return _wait_for_other(email, cookie_path, before)
    ok = tried = False
    try:
        with playwright_session() as playwright:
            browser, context, kept = open_zone(playwright, email, False, [])
            try:
                if kept:                        # 環境正被別的視窗用著，這次開到的是空的，試了也沒用
                    tried = True
                    ok = renew(context, email, cookie_path)
                else:
                    note("NOTICE", "這個帳號的登入或課程視窗還開著，沒辦法在背景續登；關掉那個視窗再試一次就好")
            finally:
                browser.close()
    except Exception as exc:
        note("WARN", f"自動續登沒有完成：{str(exc).splitlines()[0][:120]}")
    finally:
        _release(email)
    try:
        if ok:
            mark.unlink(missing_ok=True)
        elif tried:
            mark.touch()
    except OSError:
        pass
    return ok
