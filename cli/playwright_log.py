"""Structured, redacted Playwright network events for the GUI log panel."""
from __future__ import annotations

import json
import os
import re
import sys
from contextlib import contextmanager
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit

LOG_MARKER = "@@COOL_PLAYWRIGHT_LOG@@"
MAX_LOG_BODY = 16_384
SENSITIVE_NAME = re.compile(
    r"(pass(word)?|token|secret|cookie|authorization|auth|session|csrf|api[_-]?key|credential|oauth|code|state|signature)",
    re.IGNORECASE,
)
SENSITIVE_BODY_KEY = (
    r"(?:pass(?:word)?|token|secret|cookie|authorization|session|csrf|api[_-]?key|oauth|code|state|signature)"
)


def gui_logging_enabled() -> bool:
    """網路事件是給桌面程式的結構化資料（@@COOL_PLAYWRIGHT_LOG@@ + JSON），只有桌面程式啟動 CLI 時
    會設定 COOL_GUI_LOG=1。直接在終端機使用 cool 時不輸出，畫面只有人看得懂的訊息。"""
    return os.environ.get("COOL_GUI_LOG") == "1"


def _emit(event: str, **details) -> None:
    if not gui_logging_enabled():
        return
    record = {"event": event, **details}
    print(
        LOG_MARKER + json.dumps(record, ensure_ascii=False, separators=(",", ":")),
        file=sys.stdout,
        flush=True,
    )


def _safe_url(url: str) -> str:
    try:
        parts = urlsplit(url)
        query = [
            (key, "[REDACTED]" if SENSITIVE_NAME.search(key) else value)
            for key, value in parse_qsl(parts.query, keep_blank_values=True)
        ]
        return urlunsplit((parts.scheme, parts.netloc, parts.path, urlencode(query), parts.fragment))
    except ValueError:
        return url


def _safe_headers(headers: dict[str, str]) -> dict[str, str]:
    safe = {}
    for name, value in headers.items():
        if SENSITIVE_NAME.search(name):
            safe[name] = "[REDACTED]"
        elif name.lower() in ("location", "referer", "referrer"):
            safe[name] = _safe_url(value)
        else:
            safe[name] = value
    return safe


def _is_auth_endpoint(url: str) -> bool:
    parts = urlsplit(url)
    host = (parts.hostname or "").lower()
    path = parts.path.lower()
    return (
        host == "accounts.google.com"
        or host.endswith(".accounts.google.com")
        or host == "oauth2.googleapis.com"
        or any(marker in path for marker in ("/login", "/signin", "/sign-in", "/oauth", "/auth"))
    )


def _safe_json(value):
    if isinstance(value, dict):
        return {
            key: "[REDACTED]" if SENSITIVE_NAME.search(str(key)) else _safe_json(item)
            for key, item in value.items()
        }
    if isinstance(value, list):
        return [_safe_json(item) for item in value]
    return value


def _safe_body(body: str | None, content_type: str) -> str | None:
    if not body:
        return body
    content_type = content_type.lower()
    if "multipart/form-data" in content_type:
        return "[omitted: multipart payload]"

    safe_body = body
    if "json" in content_type:
        try:
            safe_body = json.dumps(
                _safe_json(json.loads(body)),
                ensure_ascii=False,
                separators=(",", ":"),
            )
        except (json.JSONDecodeError, TypeError):
            safe_body = re.sub(
                rf'(["\']?[\w.-]*{SENSITIVE_BODY_KEY}[\w.-]*["\']?\s*[:=]\s*)["\']?[^,}}"\'&\s]*',
                r'\1"[REDACTED]"',
                safe_body,
                flags=re.IGNORECASE,
            )
    elif "application/x-www-form-urlencoded" in content_type:
        from urllib.parse import parse_qsl

        safe_body = urlencode([
            (key, "[REDACTED]" if SENSITIVE_NAME.search(key) else value)
            for key, value in parse_qsl(body, keep_blank_values=True)
        ])
    elif not any(kind in content_type for kind in ("text/", "xml", "javascript")):
        return "[omitted: non-text payload]"
    else:
        def redact_input(match):
            tag = match.group(0)
            if not SENSITIVE_NAME.search(tag):
                return tag
            return re.sub(
                r'(\bvalue\s*=\s*)(?:"[^"]*"|\'[^\']*\'|[^\s>]+)',
                r'\1"[REDACTED]"',
                tag,
                count=1,
                flags=re.IGNORECASE,
            )

        safe_body = re.sub(
            r"<input\b[^>]*>",
            redact_input,
            safe_body,
            flags=re.IGNORECASE,
        )
        safe_body = re.sub(
            rf'({SENSITIVE_BODY_KEY}\s*[:=]\s*)["\']?[^,}}"\'&\s<]*',
            r'\1[REDACTED]',
            safe_body,
            flags=re.IGNORECASE,
        )

    if len(safe_body) > MAX_LOG_BODY:
        return safe_body[:MAX_LOG_BODY] + f"\n[truncated at {MAX_LOG_BODY} characters]"
    return safe_body


def installed_browser_channel() -> str | None:
    """回傳系統已安裝、可由 Playwright 以 channel 啟動的瀏覽器（msedge / chrome），沒有則回傳 None。"""
    import os
    roots = [os.environ.get("ProgramFiles", r"C:\Program Files"), os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)"),
             os.environ.get("LOCALAPPDATA", "")]
    for channel, rel in (("msedge", r"Microsoft\Edge\Application\msedge.exe"), ("chrome", r"Google\Chrome\Application\chrome.exe")):
        if any(root and os.path.isfile(os.path.join(root, rel)) for root in roots):
            return channel
    return None


_stop_waiting = None        # 有瀏覽器工作階段時：讓別的執行緒（/timer）把正在等網頁的指令叫停


def stop_waiting(error: type[BaseException], patience: float = 1.0) -> bool:
    """在正在等 Playwright 的指令裡丟出 error。回傳 False 表示現在不是在等 Playwright。"""
    stop = _stop_waiting
    return bool(stop and stop(error, patience))


@contextmanager
def playwright_session():
    """取代 sync_playwright()：中途按 Ctrl+C 也能正常關掉瀏覽器、回到 cool>。

    直接用 sync_playwright() 有兩個問題：
    1. Ctrl+C 會送給同一個終端機裡的每個程式，Playwright 的背景程式跟著被砍，離開時冒出 Connection closed 之類的錯誤。
       → 讓它用自己的（看不到的）主控台，收不到這裡的 Ctrl+C。
    2. KeyboardInterrupt 打在 Playwright 內部的事件迴圈裡，迴圈就死了，接下來 browser.close() 會永遠等下去。
       → 改成在迴圈的空檔，把中斷交給正在等結果的指令，迴圈本身繼續活著。
    """
    import asyncio
    import signal
    import subprocess
    import threading
    import time
    from greenlet import getcurrent
    from playwright.sync_api import sync_playwright

    global _stop_waiting
    manager = sync_playwright()
    caller = getcurrent()
    procs = []
    spawn = asyncio.create_subprocess_exec

    async def spawn_apart(*args, **kwargs):
        if sys.platform == "win32":
            kwargs["creationflags"] = kwargs.get("creationflags", 0) | subprocess.CREATE_NO_WINDOW
        proc = await spawn(*args, **kwargs)
        procs.append(proc)
        return proc

    def on_interrupt(signum, frame):
        loop = getattr(manager, "_loop", None)
        if getcurrent() is caller or loop is None or loop.is_closed():
            raise KeyboardInterrupt
        loop.call_soon_threadsafe(caller.throw, KeyboardInterrupt)

    def stop(error, patience):
        state, lock = {}, threading.Lock()

        def deliver():
            with lock:
                if state:
                    return
                state["by"] = "loop"
            caller.throw(error)

        loop = getattr(manager, "_loop", None)
        try:
            loop.call_soon_threadsafe(deliver)
        except (AttributeError, RuntimeError):
            return False
        deadline = time.monotonic() + patience
        while time.monotonic() < deadline and not state:
            time.sleep(0.02)
        with lock:                          # 迴圈沒有在跑（例如正在等使用者輸入）：收回，交給原本的方法
            return state.setdefault("by", "caller") == "loop"

    def kill():
        for proc in procs:
            try:
                proc.kill()
            except (OSError, ProcessLookupError):
                pass

    on_main = threading.current_thread() is threading.main_thread()
    previous = signal.signal(signal.SIGINT, on_interrupt) if on_main else None
    try:
        _stop_waiting = stop
        asyncio.create_subprocess_exec = spawn_apart
        try:
            playwright = manager.__enter__()
        finally:
            asyncio.create_subprocess_exec = spawn
        yield playwright
    finally:
        _stop_waiting = None
        if on_main:
            signal.signal(signal.SIGINT, signal.SIG_IGN)      # 收尾只要一下子，這段時間不再被打斷
        loop = getattr(manager, "_loop", None)
        if loop is not None:                # 被放棄的等待之後才回報的錯誤沒有人要看
            loop.set_exception_handler(lambda *_: None)
        guard = threading.Timer(6, kill)    # 背景程式沒有回應就直接結束它，瀏覽器會跟著關
        guard.daemon = True
        guard.start()
        try:
            manager.__exit__(None, None, None)
        except Exception:
            kill()
        finally:
            guard.cancel()
            if on_main:
                signal.signal(signal.SIGINT, previous if previous is not None else signal.default_int_handler)


def launch_browser(playwright, headless: bool):
    """優先使用系統 Edge / Chrome（免下載 Chromium），失敗再退回 Playwright 內建 Chromium。"""
    errors = []
    channel = installed_browser_channel()
    candidates = [channel] if channel else []
    for ch in ("msedge", "chrome"):
        if ch not in candidates:
            candidates.append(ch)
    for ch in candidates:
        try:
            return playwright.chromium.launch(headless=headless, channel=ch)
        except Exception as exc:
            errors.append(f"{ch}: {exc}")
    try:
        return playwright.chromium.launch(headless=headless)
    except Exception as exc:
        errors.append(f"chromium: {exc}")
        raise RuntimeError("找不到可用瀏覽器（Edge / Chrome / Playwright Chromium）：" + " | ".join(errors))


def _in_use(folder) -> bool:
    """這個環境是不是已經有瀏覽器開著。硬開的話，舊的那個瀏覽器會多跳一個空白視窗出來。"""
    lock = folder / "lockfile"            # 瀏覽器開著時獨佔這個檔，關掉就消失
    try:
        with open(lock, "rb"):
            return False
    except FileNotFoundError:
        return False
    except OSError:
        return True


def open_login_context(playwright, headless: bool, profile=None, **opts):
    """開帳號的瀏覽器環境，回傳 (關閉用的物件, context, 是否用了固定環境)。
    profile 是資料夾：Google 的登入狀態和「信任這台裝置」都留在裡面，下次不用從頭驗證。
    環境打不開（例如上一個登入視窗還開著）就改用一次性的，不讓登入整個失敗。"""
    size = {**({} if headless else {"no_viewport": True}), **opts}
    if profile is not None:
        channel = installed_browser_channel()
        folder = profile / (channel or "chromium")       # 不同瀏覽器的環境不能共用
        try:
            if _in_use(folder):
                raise RuntimeError("in use")
            folder.mkdir(parents=True, exist_ok=True)
            context = playwright.chromium.launch_persistent_context(
                str(folder), headless=headless, args=["--disk-cache-size=20000000"],
                **({"channel": channel} if channel else {}), **size)
            return context, context, True
        except Exception:
            pass
    browser = launch_browser(playwright, headless=headless)
    return browser, browser.new_context(**size), False


def attach_context_logging(context) -> None:
    """Capture network request/response metadata and safe text payloads."""
    if not gui_logging_enabled():       # 沒有人要看就完全不掛監聽，也省下讀取回應本文的成本
        return
    def on_request(request):
        is_auth_endpoint = _is_auth_endpoint(request.url)
        try:
            headers = request.all_headers()
        except Exception:
            headers = request.headers
        try:
            post_data = request.post_data
            content_type = headers.get("content-type", "")
            safe_data = (
                "[omitted: authentication endpoint]"
                if post_data and is_auth_endpoint
                else _safe_body(post_data, content_type)
            )
            if safe_data and len(safe_data) > MAX_LOG_BODY:
                safe_data = safe_data[:MAX_LOG_BODY] + f"\n[truncated at {MAX_LOG_BODY} characters]"
        except Exception:
            safe_data = "[unavailable]"
        _emit(
            "request",
            method=request.method,
            url=_safe_url(request.url),
            resource_type=request.resource_type,
            headers=_safe_headers(headers),
            body=safe_data,
        )

    def on_response(response):
        is_auth_endpoint = _is_auth_endpoint(response.url)
        try:
            headers = response.all_headers()
        except Exception:
            headers = response.headers
        content_type = headers.get("content-type", "")
        body = None
        body_error = None
        length = headers.get("content-length")
        try:
            should_read_body = (
                any(kind in content_type.lower() for kind in ("text/", "json", "xml", "javascript"))
                and (length is None or int(length) <= 1_048_576)
                and not is_auth_endpoint
            )
            if should_read_body:
                body = _safe_body(response.body().decode("utf-8", errors="replace"), content_type)
        except Exception as exc:
            body = "[unavailable]"
            body_error = str(exc)
        _emit(
            "response",
            status=response.status,
            status_text=response.status_text,
            url=_safe_url(response.url),
            headers=_safe_headers(headers),
            body=body,
            body_error=body_error,
        )

    def on_request_failed(request):
        _emit(
            "requestfailed",
            method=request.method,
            url=_safe_url(request.url),
            failure=request.failure,
        )

    context.on("request", on_request)
    context.on("response", on_response)
    context.on("requestfailed", on_request_failed)
