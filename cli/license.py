"""驗證碼：跟桌面版用同一個伺服器、同一份 license.json。一台電腦通過一次，兩邊都能用。"""
from __future__ import annotations

import base64
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
P = 0xFFFFFFFF00000001000000000000000000000000FFFFFFFFFFFFFFFFFFFFFFFF
N = 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551
B = 0x5AC635D8AA3A93E7B3EBBD55769886BC651D06B0CC53B0F63BCE3C3E27D2604B
G = (0x6B17D1F2E12C4247F8BCE6E563A440F277037D812DEB33A0F4A13945D898C296,
     0x4FE342E2FE1A7F9B8EE7EB4A7C0F9E162BCE33576B315ECECBB6406837BF51F5)


def _earlier() -> bool:
    """開始要申請之前就裝好的電腦不用申請。看的是資料夾在這台電腦上建立的時間，整包複製到別台不會跟著放行。"""
    try:
        since = float(json.loads((HERE / "license_server.json").read_text(encoding="utf-8"))["since"])
    except (OSError, ValueError, KeyError, TypeError):
        return False
    for d in (_file().parent, HERE):
        try:
            s = d.stat()
            if getattr(s, "st_birthtime", s.st_ctime) < since:
                return True
        except OSError:
            pass
    return False


def _config() -> tuple[str, str]:
    try:
        o = json.loads((HERE / "license_server.json").read_text(encoding="utf-8"))
        return str(o.get("server", "")), str(o.get("key", ""))
    except (OSError, ValueError):
        return "", ""


# ── ECDSA P-256 驗章（標準函式庫沒有，只需要驗證，所以自己算）──
def _add(a, b):
    if a is None or b is None:
        return b if a is None else a
    if a[0] == b[0]:
        if (a[1] + b[1]) % P == 0:
            return None
        k = (3 * a[0] * a[0] - 3) * pow(2 * a[1], -1, P)
    else:
        k = (b[1] - a[1]) * pow(b[0] - a[0], -1, P)
    x = (k * k - a[0] - b[0]) % P
    return x, (k * (a[0] - x) - a[1]) % P


def _mul(k, a):
    r = None
    while k:
        if k & 1:
            r = _add(r, a)
        a, k = _add(a, a), k >> 1
    return r


def verified(message: bytes, sig: bytes, key: bytes) -> bool:
    if len(key) != 64 or len(sig) != 64:
        return False
    q = int.from_bytes(key[:32], "big"), int.from_bytes(key[32:], "big")
    r, s = int.from_bytes(sig[:32], "big"), int.from_bytes(sig[32:], "big")
    if (q[1] ** 2 - q[0] ** 3 + 3 * q[0] - B) % P or not (0 < r < N and 0 < s < N):
        return False
    w = pow(s, -1, N)
    z = int.from_bytes(hashlib.sha256(message).digest(), "big")
    pt = _add(_mul(z * w % N, G), _mul(r * w % N, q))
    return pt is not None and pt[0] % N == r


def machine_id() -> str:
    import winreg
    with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Microsoft\Cryptography", 0, winreg.KEY_READ | winreg.KEY_WOW64_64KEY) as k:
        guid = winreg.QueryValueEx(k, "MachineGuid")[0]
    return hashlib.sha256(f"cool-machine-1|{guid}".encode()).hexdigest()


def _file() -> Path:
    env = os.environ.get("COOL_DATA_DIR")
    return Path(env) / "license.json" if env else Path(os.environ.get("APPDATA", str(Path.home()))) / "cool" / "license.json"


def _save(data: dict) -> None:
    f = _file()
    f.parent.mkdir(parents=True, exist_ok=True)
    tmp = f.with_suffix(".tmp")
    tmp.write_text(json.dumps(data), encoding="utf-8")
    os.replace(tmp, f)


def _good(code: str, machine: str, key: str) -> bool:
    try:
        sig = base64.urlsafe_b64decode(code.strip() + "==")
        return verified(f"cool-license-1|{machine}".encode(), sig, bytes.fromhex(key))
    except ValueError:
        return False


def _post(server: str, path: str, body: dict) -> dict:
    req = urllib.request.Request(server + path, json.dumps(body).encode(), {"Content-Type": "application/json", "User-Agent": "cool"})
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            return json.loads(r.read(20000))
    except urllib.error.HTTPError as e:
        return {"why": {429: "今天申請的人太多，明天再試一次。", 502: "申請沒有送到作者那裡，請過一會再試。"}.get(e.code, "驗證伺服器暫時有問題，請過一會再試。")}
    except (OSError, ValueError):
        return {"why": "連不到驗證伺服器，請確認網路。"}


def ensure() -> bool:
    """可以使用就回傳 True；需要的話在終端機裡走完申請。"""
    server, key = _config()
    if not server or not key or _earlier():
        return True
    machine = machine_id()
    try:
        saved = json.loads(_file().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        saved = {}
    if _good(str(saved.get("code", "")), machine, key):
        return True
    if not (sys.stdin and sys.stdin.isatty()):
        print("[FAILED] 這台電腦還沒有驗證碼。請先打開桌面版，或在終端機執行 cool 申請。")
        return False

    print("\n  cool 是免費的。作者同意後，這台電腦就能永久使用，之後不用連線驗證。")
    print("  如果你是花錢買的，請向賣家退款。")
    print(f"  電腦代號 {machine[:8].upper()}。只會送出名字、打亂過的電腦識別碼和程式版本。\n")
    try:
        res = _post(server, "/v1/status", {"machine": machine})
        while res.get("state") == "none":
            name = input("  你的名字，讓作者認得你（直接按 Enter 離開）：").strip()
            if not name:
                return False
            from .version import VERSION
            res = _post(server, "/v1/request", {"machine": machine, "name": name[:24], "version": VERSION})
        if res.get("state") == "pending":
            _save({"asked": True})
            print("  申請已經送出，等作者同意。可以按 Ctrl+C 先離開，下次打開會接著等。")
        n = 0
        while res.get("state") == "pending" or (n and res.get("why")):
            n += 1
            time.sleep(5 if n < 60 else 60)
            res = _post(server, "/v1/status", {"machine": machine})
    except (KeyboardInterrupt, EOFError):
        print()
        return False
    if res.get("state") == "approved":
        if _good(str(res.get("code", "")), machine, key):
            _save({"code": res["code"]})
            print("  通過了，可以使用。\n")
            return True
        print("  伺服器給的驗證碼對不上，請更新到最新版再試。")
    elif res.get("state") == "denied":
        print("  這次沒有通過。如果是誤會，把電腦代號告訴作者。")
    else:
        print("  " + res.get("why", "驗證伺服器暫時有問題，請過一會再試。"))
    return False
