"""/tour 引導：第一次進 cool> 時，小寵物帶著看一圈。畫面變暗，只有正在介紹的那一行是亮的。"""
from __future__ import annotations
import os
import shutil
import sys
import time

from . import settings as cfg
from . import term_input as ti
from .fullscreen import fullscreen
from .story_canvas import Canvas, CY, DK, GR, GY, WH, YE, width, wrap

# 左邊畫面上的字；引導走到哪裡，哪裡就亮起來
SCREEN = (
    ("prompt", "cool> ", "在這裡打指令，按 Enter 執行"),
    ("", "", ""),
    ("login", "cool -l", "登入帳號"),
    ("url", "cool -u -w", "貼上課程連結"),
    ("go", "cool -g", "開啟課程連結組"),
    ("time", "cool -t", "取得學習時數"),
    ("", "", ""),
    ("mod", "cool -g > /timer 30:00", "30 分鐘後自動關閉"),
    ("fun", "/pet　/focus 25", "小寵物、專注鐘"),
    ("help", "cool -h　/set　/tour", "說明、設定、再看一次引導"),
)

STEPS = (
    ("prompt", "這一行是 cool>", "所有事都從這裡開始：打一行指令，按 Enter 就會執行。打錯了也沒關係，我會提醒你是不是想打別的。"),
    ("login", "第一步：登入", "輸入 cool -l，會打開瀏覽器讓你登入 Cool English。驗證由你自己操作，成功後才會記住。"),
    ("url", "第二步：貼上課程", "輸入 cool -u -w，把課程網址整段貼上，再取個名字，就成為一組。"),
    ("go", "第三步：打開課程", "輸入 cool -g，選一組，整組課程一起打開，不用一個一個點。"),
    ("time", "第四步：看時數", "輸入 cool -t，會列出每個月的學習時數，和這個月的門檻比一比。"),
    ("mod", "指令後面可以加條件", "用 > 接在後面：/timer 限制時間、/at 指定幾點開始、/repeat 重複幾次、/show 顯示瀏覽器。"),
    ("fun", "累了就找我", "/pet 可以跟我玩，/pet always 讓我一直待在最下面。/focus 後面接分鐘數，1 到 240 都行。"),
    ("help", "忘了就問", "任何指令後面加 -h 都有詳細說明。/set 可以調整所有設定，/tour 會再帶你走一次。"),
)

MIN_COLS, MIN_ROWS = 44, 16


def _size() -> tuple[int, int]:
    s = shutil.get_terminal_size((80, 24))
    return s.columns - 1, s.lines


def usable() -> bool:
    w, h = _size()
    return os.name == "nt" and sys.stdin.isatty() and sys.stdout.isatty() and w >= MIN_COLS and h >= MIN_ROWS


def _pet() -> tuple[str, str]:
    from . import pet_art
    kind = cfg.get("pet.species")
    return cfg.get("pet.name") or pet_art.default_name(kind), pet_art.SPECIES[kind][0]


def render(step: int, t: float, w: int, h: int) -> Canvas:
    """step 是 -1 時問要用哪一種方式。"""
    from .pet import make_sprite, palette_for
    c = Canvas(w, h)
    asking = step < 0
    name, kind = _pet()
    if asking:
        title, text = f"嗨，我是{name}，一隻{kind}", "第一次用 cool 嗎？我可以帶你看一圈，大約一分鐘；也可以看完整的動畫介紹。"
    else:
        _, title, text = STEPS[step]
    art = make_sprite("happy" if step == len(STEPS) - 1 or t < 1 else "idle", "c", 1, t, "medium")
    pw, ph = len(art[0]), len(art) // 2
    show_pet = w >= pw + 44
    left = pw + 3 if show_pet else 1
    body = wrap(text, min(w - left - 7, 72))          # 標點可以超出 2 格，先留好
    box_h = max(len(body) + 4, ph if show_pet else 0)
    foot = h - box_h - 2

    if asking:
        rows = (("Enter", "帶我走一圈"), ("S", "看完整的動畫介紹（/story）"), ("Esc", "先不用"))
        c.put(2, 1, "cool", CY)
        for i, (key, label) in enumerate(rows):
            y = max(3, foot // 2 - 2) + i * 2
            c.put(4, y, f"{key:<6}", YE)
            c.put(11, y, label, WH)
    else:
        shown = [r for r in SCREEN if r[1]] if foot < len(SCREEN) + 2 else SCREEN
        top = max(0, (foot - len(shown)) // 2)
        at = next(i for i, r in enumerate(shown) if r[0] == STEPS[step][0])
        first = max(0, min(at - (foot - 1) // 2, len(shown) - foot)) if len(shown) > foot else 0      # 視窗很矮：捲到正在介紹的那一行
        for i, (key, cmd, note) in enumerate(shown[first:first + foot]):
            on = key == STEPS[step][0]
            y = top + i
            if on:
                c.put(1, y, "▶", YE)
            c.put(3, y, cmd, CY if on else DK)
            x = 3 + max(26, width(cmd) + 2)
            if x + width(note) < w:
                c.put(x, y, note, WH if on else DK)
            if on and key == "prompt" and int(t * 2) % 2 == 0:
                c.put(3 + width(cmd), y, "█", CY)

    y = h - box_h - 1
    if show_pet:
        c.pixels(1, y + box_h - ph, art, palette_for())
    c.box(left, y, w - left - 1, box_h, title, GR)
    for i, line in enumerate(body):
        c.put(left + 2, y + 1 + i, line, WH)
    if not asking:
        c.put(left + 2, y + box_h - 2, "●" * (step + 1) + "○" * (len(STEPS) - step - 1), GR)
        hint = "Enter 完成" if step == len(STEPS) - 1 else "Enter 下一步"
        c.put(1, h - 1, f"{hint}　← 上一步　Esc 離開", GY)
    return c


@fullscreen
def _run(step: int) -> str:
    """回傳 done（走完）、skip（離開）或 story（改看完整介紹）。"""
    out = sys.stdout
    ti.enable_vt_input()
    out.write("\033[?1049h\033[?25l\033[2J" + ti.mouse_on())
    size, began = _size(), time.monotonic()
    try:
        while True:
            now = _size()
            if now != size:
                size = now
                out.write("\033[2J")
            out.write("\033[H" + "\n".join(render(step, time.monotonic() - began, max(size[0], MIN_COLS), max(size[1], MIN_ROWS)).lines()))
            out.flush()
            time.sleep(0.06)
            for ev in ti.read_events():
                move = 0
                if ev in (("key", "esc"), ("char", "q"), ("char", "Q"), ("char", "\x03")):
                    return "skip"
                if step < 0 and ev in (("char", "s"), ("char", "S")):
                    return "story"
                if ev in (("char", "\r"), ("char", "\n"), ("char", " "), ("key", "next")) or ev[0] == "mouse" and ev[1] == 0 and ev[4]:
                    move = 1
                elif ev == ("key", "prev") and step > 0:
                    move = -1
                if move:
                    step, began = step + move, time.monotonic()
                    if step >= len(STEPS):
                        return "done"
    except KeyboardInterrupt:
        return "skip"
    finally:
        out.write(ti.MOUSE_OFF + "\033[0m\033[?25h\033[?1049l")
        out.flush()
        ti.restore_input()


def run_tour(args: list[str]) -> bool:
    if args:
        from .help import CMD_HELP
        print(CMD_HELP["tour"])
        return args[0] in ("-h", "--help", "/help")
    if not usable():
        for _, title, text in STEPS:
            print(f"{title}\n  {text}")
        return True
    _finish(_run(0))
    return True


def _finish(how: str) -> None:
    cfg.put("startup.tour", False)
    if how == "story":
        from .story import show_story
        show_story(1)
    print("\033[1;32m✓ 可以開始了：先輸入 cool -l 登入\033[0m" if how == "done" else "\033[2m想看引導時，輸入 /tour\033[0m")


def first_time(mgr) -> None:
    """第一次進 cool>：還沒有任何帳號、也還沒看過，才會問。"""
    if not cfg.get("startup.tour") or not usable():
        return
    if mgr.accounts:                                             # 已經在用的人
        cfg.put("startup.tour", False)
        return
    _finish(_run(-1))


__all__ = ["run_tour", "first_time"]
