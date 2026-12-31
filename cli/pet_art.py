"""小寵物的點陣圖產生器：用幾何形狀「程序式」畫出來，所以同一隻寵物可以畫成任何解析度（10×8 到 28×24 像素），
邊緣有深色描邊、身體有受光／背光的色階，看起來清楚不糊。

每個字元代表一個像素（Canvas.pixels 一個字元＝上下兩個像素）：
  . 透明　O 描邊　B 主色　S 主色暗面　H 主色亮面　D 深色（耳朵／斑紋／腳）　W 淺色（肚子／口鼻）
  P 粉（鼻／耳內／腮紅）　K 眼睛深色　E 眼白　R 嘴／舌頭　Y 黃橘（嘴喙／腳蹼）　T 尾巴
"""
from __future__ import annotations
import math

SIZES = {"small": (10, 8), "medium": (14, 12), "large": (20, 16), "huge": (28, 24)}      # 像素寬×高；列數 = 高 ÷ 2
COMMON = {"K": (40, 30, 52), "E": (255, 255, 255), "R": (226, 84, 100), "P": (255, 140, 165), "Y": (255, 180, 60)}

TINTS = {   # 換毛色：只改主色系（B 主色、S 暗面、H 亮面、T 尾巴）
    "orange": {"B": (255, 165, 72), "S": (214, 118, 44), "H": (255, 196, 120), "T": (236, 138, 56)},
    "black": {"B": (76, 76, 96), "S": (44, 44, 62), "H": (120, 120, 148), "T": (58, 58, 76)},
    "gray": {"B": (152, 160, 172), "S": (112, 120, 136), "H": (200, 206, 216), "T": (124, 132, 146)},
    "white": {"B": (247, 243, 237), "S": (208, 200, 192), "H": (255, 255, 255), "T": (226, 219, 211)},
    "blue": {"B": (112, 162, 242), "S": (72, 112, 204), "H": (164, 200, 255), "T": (86, 132, 222)},
    "pink": {"B": (255, 150, 190), "S": (222, 104, 152), "H": (255, 196, 222), "T": (238, 128, 170)},
    "green": {"B": (120, 210, 130), "S": (76, 160, 90), "H": (180, 240, 186), "T": (96, 186, 108)},
}
TINT_LABELS = (("auto", "原本的毛色"), ("orange", "橘"), ("black", "黑"), ("gray", "灰"), ("white", "白"),
               ("blue", "藍"), ("pink", "粉"), ("green", "綠"))

SKINS = {   # 特別的皮膚：每一種寵物都能穿，要用小遊戲的積分換（名稱、積分、顏色）
    "sakura": ("櫻花", 200, {"B": (255, 190, 210), "S": (232, 140, 172), "H": (255, 224, 234), "D": (196, 84, 124), "W": (255, 246, 248), "T": (240, 150, 184), "O": (116, 46, 78), "P": (255, 120, 160)}),
    "mint": ("薄荷", 200, {"B": (150, 232, 208), "S": (96, 190, 168), "H": (206, 250, 236), "D": (46, 128, 116), "W": (240, 255, 250), "T": (112, 208, 184), "O": (22, 78, 74)}),
    "candy": ("糖果", 300, {"B": (255, 158, 214), "S": (150, 130, 250), "H": (255, 214, 240), "D": (92, 190, 255), "W": (255, 250, 214), "T": (255, 208, 92), "O": (98, 52, 130), "P": (255, 104, 150)}),
    "ice": ("冰晶", 400, {"B": (172, 222, 255), "S": (112, 172, 236), "H": (236, 250, 255), "D": (62, 118, 204), "W": (246, 253, 255), "T": (134, 196, 250), "O": (28, 62, 126), "P": (150, 190, 255)}),
    "lava": ("熔岩", 500, {"B": (74, 44, 54), "S": (255, 110, 40), "H": (112, 66, 72), "D": (255, 172, 48), "W": (255, 132, 54), "T": (255, 92, 40), "O": (34, 16, 26), "P": (255, 214, 92), "K": (255, 226, 120), "E": (255, 255, 236)}),
    "galaxy": ("星空", 600, {"B": (66, 56, 138), "S": (38, 32, 92), "H": (124, 104, 214), "D": (226, 120, 232), "W": (150, 196, 255), "T": (112, 220, 244), "O": (16, 12, 46), "P": (255, 150, 220), "K": (240, 240, 255), "E": (255, 240, 150)}),
    "robot": ("機械", 700, {"B": (174, 186, 202), "S": (118, 130, 150), "H": (228, 236, 246), "D": (64, 76, 98), "W": (92, 226, 236), "T": (98, 110, 132), "O": (34, 42, 60), "P": (255, 106, 92), "K": (20, 34, 52), "E": (122, 250, 255)}),
    "gold": ("黃金", 1000, {"B": (250, 204, 74), "S": (206, 146, 28), "H": (255, 242, 170), "D": (160, 100, 16), "W": (255, 248, 206), "T": (232, 176, 44), "O": (92, 54, 8), "P": (255, 170, 110)}),
}
PRICES = {"frog": 300, "hamster": 300, "owl": 450, "turtle": 450, "unicorn": 800, "dragon": 1000}      # 用積分換的寵物，其他的一開始就有


class Grid:
    def __init__(self, w: int, h: int) -> None:
        self.w, self.h = w, h
        self.g = [["."] * w for _ in range(h)]

    def px(self, x: float, y: float, ch: str) -> None:
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.g[y][x] = ch

    def get(self, x: int, y: int) -> str:
        return self.g[y][x] if 0 <= x < self.w and 0 <= y < self.h else "."

    def ell(self, cx: float, cy: float, rx: float, ry: float, ch: str) -> None:
        rx, ry = max(rx, 0.5), max(ry, 0.5)
        for y in range(self.h):
            for x in range(self.w):
                if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                    self.g[y][x] = ch

    def tri(self, a, b, c, ch: str) -> None:
        def side(p, q, r):
            return (p[0] - r[0]) * (q[1] - r[1]) - (q[0] - r[0]) * (p[1] - r[1])
        for y in range(self.h):
            for x in range(self.w):
                p = (x + 0.5, y + 0.5)
                d1, d2, d3 = side(p, a, b), side(p, b, c), side(p, c, a)
                if not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0)):
                    self.g[y][x] = ch

    def rect(self, x: float, y: float, w: int, h: int, ch: str) -> None:
        for j in range(h):
            for i in range(w):
                self.px(x + i, y + j, ch)

    def line(self, x0: float, y0: float, x1: float, y1: float, ch: str, thick: int = 1) -> None:
        n = int(max(abs(x1 - x0), abs(y1 - y0))) * 2 + 1
        for k in range(n + 1):
            t = k / n
            self.rect(round(x0 + (x1 - x0) * t - (thick - 1) / 2), round(y0 + (y1 - y0) * t - (thick - 1) / 2), thick, thick, ch)

    def finish(self) -> list[str]:
        """色階（下緣暗、左上亮）＋ 外圍描邊。"""
        g = self.g
        shaded = [row[:] for row in g]
        for y in range(self.h):
            for x in range(self.w):
                if g[y][x] == "B":
                    if self.get(x, y + 1) in (".", "O"):
                        shaded[y][x] = "S"
                    elif self.get(x - 1, y) == "." and self.get(x, y - 1) == "." or (self.get(x, y - 1) == "." and self.get(x - 1, y - 1) == "." and self.w >= 14):
                        shaded[y][x] = "H"
        for y in range(self.h):
            for x in range(self.w):
                if shaded[y][x] == "." and any(g[yy][xx] != "." for xx, yy in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                                              if 0 <= xx < self.w and 0 <= yy < self.h):
                    shaded[y][x] = "O"
        return ["".join(r) for r in shaded]


class Pose:
    """動作參數：身體上下 bob、面向 dx、眼睛／嘴巴樣式、腳的姿勢、尾巴格。"""
    def __init__(self, state: str, face: str, direction: int, t: float, w: int) -> None:
        step = int(t * 6) % 2
        self.dx = 0 if w < 12 else (1 if direction > 0 else -1)
        self.legs = {"walk": "walk", "goto": "walk", "sit": "sit", "sleep": "sit", "air": "air", "grab": "air"}.get(state, "stand")
        self.step = step
        self.bob = 1 if (state in ("walk", "goto") and step) or (state == "happy" and int(t * 5) % 2) else 0
        self.sunk = 1 if state in ("sleep", "sit") else 0
        eyes = {"c": "open", "l": "open", "r": "open", "blink": "blink", "happy": "happy", "grab": "grab", "dizzy": "dizzy",
                "sleep": "blink", "sad": "sad"}.get(face, "open")
        if state == "sleep":
            eyes = "blink"
        elif state == "happy" and face in ("c", "l", "r"):
            eyes = "happy"
        elif state == "sad":
            eyes = "sad"
        self.eyes = eyes
        self.mouth = {"happy": "open", "grab": "open", "dizzy": "frown", "sad": "frown", "munch": "chew"}.get(state, "smile" if eyes == "happy" else "none")
        if state == "munch":
            self.mouth = "open" if int(t * 8) % 2 else "closed"
        self.tail = int(t * (6 if state == "happy" else 2.5)) % 3 if state != "sleep" else 1
        self.cheek = state == "happy"


def _eyes(g: Grid, p: Pose, cxl: float, cxr: float, cy: float, fg: str = "K", small: bool = False) -> None:
    w, h = g.w, g.h
    ew, eh = max(1, round(w * 0.10)), max(1, round(h * 0.15))
    if small:
        ew, eh = 1, max(1, eh - 1)
    for cx in (cxl, cxr):
        x, y = round(cx - ew / 2 + p.dx * 0.5), round(cy - eh / 2)
        if p.eyes == "open":
            g.rect(x, y, ew, eh, fg)
            if ew >= 2 and eh >= 2:
                g.px(x, y, "E")
        elif p.eyes == "blink":
            g.rect(x - (1 if ew > 1 else 0), y + eh - 1, ew + (1 if ew > 1 else 0), 1, fg)
        elif p.eyes == "happy":
            for i in range(ew + 1):
                g.px(x + i - (0 if ew > 1 else 0), y + (1 if i in (0, ew) else 0), fg)
        elif p.eyes == "sad":
            g.rect(x, y, ew, eh, fg)
            g.px(x + (ew - 1 if cx > w / 2 else 0), y + eh, "E")
        elif p.eyes == "dizzy":
            for i in range(ew + 1):
                for j in range(eh + 1):
                    if i * eh // max(ew, 1) == j or (ew - i) * eh // max(ew, 1) == j:
                        g.px(x + i, y + j, fg)
        elif p.eyes == "grab":
            g.rect(x - 1 if w >= 12 else x, y - (1 if h >= 12 else 0), ew + (2 if w >= 12 else 1), eh + (1 if h >= 12 else 0), "E")
            g.rect(x, y, ew, eh, "K")


def _mouth(g: Grid, p: Pose, cx: float, cy: float) -> None:
    cx = cx + p.dx * 0.5
    if p.mouth in ("smile",):
        g.px(cx - 1, cy, "K"); g.px(cx, cy + 1, "K"); g.px(cx + 1, cy, "K")
    elif p.mouth == "open":
        g.rect(round(cx - 1), round(cy), 2, 2 if g.h >= 12 else 1, "R")
    elif p.mouth == "frown":
        g.px(cx - 1, cy + 1, "K"); g.px(cx, cy, "K"); g.px(cx + 1, cy + 1, "K")
    elif p.mouth == "closed":
        g.px(cx, cy, "K")


def _feet(g: Grid, p: Pose, color: str, xs=(0.34, 0.66), ry: float = 0.06) -> None:
    w, h = g.w, g.h
    for k, fx in enumerate(xs):
        y = h * (1 - ry * 1.6)
        x = w * fx
        if p.legs == "walk":
            lift = 1 if (k + p.step) % 2 else 0
            y -= lift
        elif p.legs == "air":
            x += (-1 if k == 0 else 1) * max(1, w // 14)
            y -= 1
        elif p.legs == "sit":
            x += (1 if k == 0 else -1) * max(0, w // 14)
        g.ell(x, y, w * 0.10, h * ry, color)


def _body(g: Grid, p: Pose, cy: float, rx: float, ry: float, color: str = "B", belly: str | None = "W") -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    g.ell(w * 0.5, h * cy + oy, w * rx, h * ry, color)
    if belly:
        g.ell(w * 0.5, h * (cy + 0.03) + oy, w * rx * 0.5, h * ry * 0.62, belly)


def _tail(g: Grid, p: Pose, direction: int, color: str, base=(0.80, 0.82), tip=(0.97, 0.62), thick: float = 0.085) -> None:
    w, h = g.w, g.h
    sgn = -1 if direction > 0 else 1                         # 看右邊時尾巴在左邊
    bx, by = (0.5 + sgn * (base[0] - 0.5)) * w, base[1] * h + p.sunk
    tx, ty = (0.5 + sgn * (tip[0] - 0.5)) * w, (tip[1] + (p.tail - 1) * 0.07) * h + p.sunk
    g.line(bx, by, tx, ty, color, max(1, round(w * thick)))


# ───────────────────────────── 八種動物 ─────────────────────────────
def draw_cat(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    _tail(g, p, d, "T")
    _body(g, p, 0.80, 0.27, 0.19)
    for s in (-1, 1):
        ex = 0.5 + s * 0.38
        g.tri((w * (0.5 + s * 0.40), h * 0.36 + oy), (w * (0.5 + s * 0.35), h * 0.03 + oy), (w * (0.5 + s * 0.08), h * 0.16 + oy), "B")
        if w >= 12:
            g.tri((w * (0.5 + s * 0.34), h * 0.30 + oy), (w * (0.5 + s * 0.32), h * 0.10 + oy), (w * (0.5 + s * 0.16), h * 0.19 + oy), "P")
    g.ell(w * 0.5, h * 0.42 + oy, w * 0.40, h * 0.33, "B")
    if w >= 12:
        for dx in (-1, 0, 1):
            g.rect(w * 0.5 + dx * max(1, w * 0.09), h * 0.10 + oy, 1, 2 if h >= 12 else 1, "D")
    _eyes(g, p, w * 0.31, w * 0.69, h * 0.45 + oy)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.55 + oy), 2 if w >= 12 else 1, 1, "P")
    _mouth(g, p, w * 0.5, h * 0.60 + oy)
    if p.cheek and w >= 12:
        g.px(w * 0.18, h * 0.58 + oy, "P"); g.px(w * 0.82 - 1, h * 0.58 + oy, "P")
    _feet(g, p, "D")


def draw_dog(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    _tail(g, p, d, "T", base=(0.80, 0.80), tip=(0.94, 0.60))
    _body(g, p, 0.80, 0.27, 0.19)
    for s in (-1, 1):
        g.ell(w * (0.5 + s * 0.40), h * 0.40 + oy + (1 if p.eyes == "sad" else 0), w * 0.10, h * 0.20, "D")
    g.ell(w * 0.5, h * 0.42 + oy, w * 0.37, h * 0.32, "B")
    g.ell(w * 0.5, h * 0.58 + oy, w * 0.20, h * 0.15, "W")
    g.ell(w * 0.31, h * 0.38 + oy, w * 0.10, h * 0.13, "D")                         # 一邊眼圈的斑點
    _eyes(g, p, w * 0.31, w * 0.69, h * 0.40 + oy)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.50 + oy), 2 if w >= 12 else 1, 1, "K")
    _mouth(g, p, w * 0.5, h * 0.60 + oy)
    if p.mouth == "open":
        g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.66 + oy), 2, 1, "R")
    _feet(g, p, "D")


def draw_rabbit(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    g.ell(w * (0.84 if d < 0 else 0.16), h * 0.86 + p.sunk, w * 0.09, w * 0.09 * 0.9, "W")        # 圓尾巴
    _body(g, p, 0.85, 0.25, 0.14)
    lean = 1 if p.eyes == "sad" else 0
    for s in (-1, 1):
        g.ell(w * (0.5 + s * 0.17) + s * lean, h * 0.17 + oy + lean, w * 0.09, h * 0.19, "B")
        if w >= 12:
            g.ell(w * (0.5 + s * 0.17) + s * lean, h * 0.18 + oy + lean, w * 0.04, h * 0.14, "P")
    g.ell(w * 0.5, h * 0.55 + oy, w * 0.36, h * 0.27, "B")
    _eyes(g, p, w * 0.32, w * 0.68, h * 0.55 + oy)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.63 + oy), 2 if w >= 12 else 1, 1, "P")
    _mouth(g, p, w * 0.5, h * 0.68 + oy)
    if p.mouth in ("open", "smile") and w >= 12:
        g.px(w * 0.5 - 1 + p.dx * 0.5, h * 0.74 + oy, "E")
    if p.cheek and w >= 12:
        g.px(w * 0.20, h * 0.66 + oy, "P"); g.px(w * 0.80 - 1, h * 0.66 + oy, "P")
    _feet(g, p, "D", ry=0.05)


def draw_fox(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    sgn = -1 if d > 0 else 1
    tx = w * (0.5 + sgn * 0.36)
    g.ell(tx, h * 0.72 + p.sunk, w * 0.14, h * 0.20, "T")
    g.ell(tx + sgn * w * 0.02, h * (0.58 + (p.tail - 1) * 0.03) + p.sunk, w * 0.08, h * 0.09, "W")
    _body(g, p, 0.80, 0.26, 0.19)
    for s in (-1, 1):
        a, b, c = (w * (0.5 + s * 0.40), h * 0.36 + oy), (w * (0.5 + s * 0.36), h * 0.02 + oy), (w * (0.5 + s * 0.08), h * 0.16 + oy)
        g.tri(a, b, c, "B")
        g.tri((w * (0.5 + s * 0.37), h * 0.14 + oy), (w * (0.5 + s * 0.36), h * 0.02 + oy), (w * (0.5 + s * 0.27), h * 0.09 + oy), "D")
    g.ell(w * 0.5, h * 0.42 + oy, w * 0.40, h * 0.32, "B")
    for s in (-1, 1):
        g.ell(w * (0.5 + s * 0.24), h * 0.60 + oy, w * 0.16, h * 0.12, "W")
    g.ell(w * 0.5, h * 0.64 + oy, w * 0.14, h * 0.09, "W")
    _eyes(g, p, w * 0.31, w * 0.69, h * 0.44 + oy)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.56 + oy), 2 if w >= 12 else 1, 1, "K")
    _mouth(g, p, w * 0.5, h * 0.64 + oy)
    _feet(g, p, "D")


def draw_panda(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    for s in (-1, 1):                                          # 黑手臂
        g.ell(w * (0.5 + s * 0.30), h * 0.80 + oy, w * 0.09, h * 0.13, "D")
    _body(g, p, 0.80, 0.27, 0.19, color="W", belly=None)
    for s in (-1, 1):
        g.ell(w * (0.5 + s * 0.31), h * 0.15 + oy, w * 0.12, h * 0.11, "D")
    g.ell(w * 0.5, h * 0.42 + oy, w * 0.40, h * 0.33, "W")
    for s in (-1, 1):
        g.ell(w * (0.5 + s * 0.19) + s * p.dx * 0.3, h * 0.45 + oy, w * 0.13, h * 0.16, "D")
    _eyes(g, p, w * 0.31, w * 0.69, h * 0.45 + oy, fg="E", small=True)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.57 + oy), 2 if w >= 12 else 1, 1, "K")
    _mouth(g, p, w * 0.5, h * 0.63 + oy)
    _feet(g, p, "D")


def draw_penguin(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    for s in (-1, 1):                                          # 鰭
        g.ell(w * (0.5 + s * 0.40), h * 0.60 + oy + (1 if p.legs == "air" else 0), w * 0.07, h * 0.18, "D")
    g.ell(w * 0.5, h * 0.50 + oy, w * 0.38, h * 0.46, "B")
    g.ell(w * 0.5, h * 0.64 + oy, w * 0.25, h * 0.29, "W")
    g.ell(w * 0.5, h * 0.40 + oy, w * 0.27, h * 0.15, "W")
    _eyes(g, p, w * 0.36, w * 0.64, h * 0.38 + oy)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.48 + oy), 2 if w >= 12 else 1, 1, "Y")
    if p.mouth == "open":
        g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.52 + oy), 2, 1, "R")
    elif w >= 14:
        g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.52 + oy), 2, 1, "Y")
    _feet(g, p, "Y", xs=(0.36, 0.64))


def draw_chick(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    g.ell(w * 0.5, h * 0.56 + oy, w * 0.41, h * 0.42, "B")
    for s in (-1, 1):
        g.ell(w * (0.5 + s * 0.38), h * 0.64 + oy + (-1 if p.legs == "air" else 0), w * 0.08, h * 0.14, "S")
    for k in (-1, 0, 1):
        g.px(w * 0.5 + k * max(1, w * 0.07), h * 0.12 + oy - (1 if k == 0 else 0) + 1, "Y")
    _eyes(g, p, w * 0.32, w * 0.68, h * 0.44 + oy)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.54 + oy), 2 if w >= 12 else 1, 1, "Y")
    if p.mouth == "open":
        g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.58 + oy), 2, 1, "R")
    elif w >= 12:
        g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.58 + oy), 2, 1, "Y")
    if w >= 12:
        g.px(w * 0.18, h * 0.56 + oy, "P"); g.px(w * 0.82 - 1, h * 0.56 + oy, "P")
    _feet(g, p, "Y", xs=(0.38, 0.62), ry=0.05)


def draw_slime(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    squash = 0.06 if p.bob else (-0.04 if p.legs == "air" else 0)
    sink = p.sunk
    g.ell(w * 0.5, h * 0.72 + sink, w * (0.44 + squash), h * (0.26 - squash * 0.8), "B")
    g.ell(w * 0.5, h * 0.60 + sink, w * (0.34 + squash * 0.5), h * (0.30 - squash), "B")
    g.tri((w * 0.5 - 1.5, h * 0.18 + sink), (w * 0.5 + 1.5, h * 0.18 + sink), (w * 0.5, h * 0.06 + sink), "B") if w >= 14 else None
    if w >= 12:
        g.ell(w * 0.30, h * 0.48 + sink, w * 0.07, h * 0.07, "H")
    _eyes(g, p, w * 0.33, w * 0.67, h * 0.62 + sink)
    _mouth(g, p, w * 0.5, h * 0.74 + sink)


# ───────────────────────────── 用積分換的六種 ─────────────────────────────
def draw_owl(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    for s in (-1, 1):                                          # 耳羽、翅膀
        g.tri((w * (0.5 + s * 0.40), h * 0.30 + oy), (w * (0.5 + s * 0.38), h * 0.00 + oy), (w * (0.5 + s * 0.12), h * 0.18 + oy), "D")
        g.ell(w * (0.5 + s * 0.38), h * 0.66 + oy + (-1 if p.legs == "air" else 0), w * 0.09, h * 0.20, "D")
    g.ell(w * 0.5, h * 0.53 + oy, w * 0.38, h * 0.43, "B")
    g.ell(w * 0.5, h * 0.74 + oy, w * 0.22, h * 0.19, "W")
    if w >= 14:
        for k in (-1, 1):
            g.px(w * 0.5 + k * w * 0.09, h * 0.72 + oy, "T"); g.px(w * 0.5, h * 0.80 + oy, "T")
    for s in (-1, 1):                                          # 大眼圈
        g.ell(w * (0.5 + s * 0.18), h * 0.39 + oy, w * 0.17, h * 0.19, "W")
    _eyes(g, p, w * 0.33, w * 0.67, h * 0.39 + oy)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.48 + oy), 2 if w >= 12 else 1, 2 if h >= 16 else 1, "Y")
    if p.mouth == "open":
        g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.60 + oy), 2, 1, "R")
    _feet(g, p, "Y", xs=(0.38, 0.62), ry=0.05)


def draw_frog(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    for s in (-1, 1):                                          # 大腿
        g.ell(w * (0.5 + s * 0.32), h * 0.84 + p.sunk - (1 if p.legs == "air" else 0), w * 0.13, h * 0.12, "D")
    _body(g, p, 0.76, 0.30, 0.20)
    g.ell(w * 0.5, h * 0.48 + oy, w * 0.43, h * 0.25, "B")
    for s in (-1, 1):                                          # 眼睛長在頭頂
        g.ell(w * (0.5 + s * 0.24), h * 0.24 + oy, w * 0.16, h * 0.19, "B")
        g.ell(w * (0.5 + s * 0.24), h * 0.24 + oy, w * 0.11, h * 0.13, "W")
    _eyes(g, p, w * 0.27, w * 0.73, h * 0.25 + oy)
    if w >= 12:
        g.px(w * 0.15, h * 0.50 + oy, "P"); g.px(w * 0.85 - 1, h * 0.50 + oy, "P")
    if p.mouth == "open":
        g.rect(round(w * 0.5 - 2 + p.dx * 0.5), round(h * 0.55 + oy), 4 if w >= 12 else 2, 2 if h >= 12 else 1, "R")
    else:                                                       # 寬寬的嘴
        half = max(1, round(w * 0.17))
        for i in range(-half, half + 1):
            up = abs(i) == half and p.mouth != "frown"
            g.px(w * 0.5 + i + p.dx * 0.5 - 0.5, h * 0.58 + oy - (1 if up else 0), "D")
    _feet(g, p, "S", xs=(0.28, 0.72), ry=0.05)


def draw_hamster(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    for s in (-1, 1):
        g.ell(w * (0.5 + s * 0.29), h * 0.16 + oy, w * 0.11, h * 0.12, "B")
        if w >= 12:
            g.ell(w * (0.5 + s * 0.29), h * 0.17 + oy, w * 0.06, h * 0.07, "P")
    g.ell(w * 0.5, h * 0.72 + oy, w * 0.36, h * 0.24, "B")
    g.ell(w * 0.5, h * 0.44 + oy, w * 0.41, h * 0.32, "B")
    g.tri((w * 0.5 - w * 0.07, h * 0.11 + oy), (w * 0.5 + w * 0.07, h * 0.11 + oy), (w * 0.5, h * 0.42 + oy), "D")
    g.ell(w * 0.5, h * 0.80 + oy, w * 0.24, h * 0.15, "W")
    for s in (-1, 1):                                          # 塞滿的臉頰，吃東西時更鼓
        puff = 0.03 if p.mouth in ("closed", "open") else 0
        g.ell(w * (0.5 + s * 0.23), h * 0.58 + oy, w * (0.17 + puff), h * (0.14 + puff), "W")
    _eyes(g, p, w * 0.31, w * 0.69, h * 0.41 + oy)
    g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.51 + oy), 2 if w >= 12 else 1, 1, "P")
    _mouth(g, p, w * 0.5, h * 0.57 + oy)
    if w >= 14:                                                # 抱著瓜子
        g.rect(round(w * 0.5 - 1), round(h * 0.75 + oy), 2, 2, "D")
    _feet(g, p, "P", ry=0.05)


def draw_turtle(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    for s in (-1, 1):
        g.ell(w * (0.5 + s * 0.40), h * 0.76 + oy, w * 0.10, h * 0.09, "B")
    g.ell(w * 0.5, h * 0.62 + oy, w * 0.41, h * 0.33, "D")      # 背後的殼
    g.ell(w * 0.5, h * 0.60 + oy, w * 0.35, h * 0.27, "T")
    if w >= 14:
        for s in (-1, 1):
            g.line(w * (0.5 + s * 0.34), h * 0.58 + oy, w * (0.5 + s * 0.22), h * 0.62 + oy, "D")
    g.ell(w * 0.5, h * 0.78 + oy, w * 0.22, h * 0.16, "W")
    g.ell(w * 0.5, h * 0.36 + oy, w * 0.30, h * 0.30, "B")
    _eyes(g, p, w * 0.36, w * 0.64, h * 0.36 + oy)
    if w >= 12:
        g.px(w * 0.27, h * 0.46 + oy, "P"); g.px(w * 0.73 - 1, h * 0.46 + oy, "P")
    _mouth(g, p, w * 0.5, h * 0.50 + oy)
    if p.mouth == "none":
        g.rect(round(w * 0.5 - 1 + p.dx * 0.5), round(h * 0.51 + oy), 2 if w >= 12 else 1, 1, "D")
    _feet(g, p, "S", xs=(0.33, 0.67), ry=0.06)


def draw_unicorn(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    sgn = -1 if d > 0 else 1                                   # 鬃毛、尾巴在背後那一邊
    _tail(g, p, d, "T", base=(0.78, 0.80), tip=(0.96, 0.72), thick=0.12)
    _body(g, p, 0.81, 0.26, 0.18, belly=None)
    for s in (-1, 1):
        g.tri((w * (0.5 + s * 0.34), h * 0.34 + oy), (w * (0.5 + s * 0.35), h * 0.10 + oy), (w * (0.5 + s * 0.14), h * 0.22 + oy), "B")
    g.ell(w * 0.5, h * 0.48 + oy, w * 0.36, h * 0.29, "B")
    g.ell(w * (0.5 + sgn * 0.34), h * 0.46 + oy, w * 0.10, h * 0.25, "T")
    g.ell(w * (0.5 + sgn * 0.13), h * 0.24 + oy, w * 0.15, h * 0.09, "T")
    if w >= 14:
        g.ell(w * (0.5 + sgn * 0.36), h * 0.60 + oy, w * 0.07, h * 0.12, "D")
        g.ell(w * (0.5 + sgn * 0.20), h * 0.21 + oy, w * 0.07, h * 0.05, "D")
    g.tri((w * 0.5 - max(1.4, w * 0.09), h * 0.24 + oy), (w * 0.5 + max(1.4, w * 0.09), h * 0.24 + oy), (w * 0.5 + p.dx * 0.5, h * -0.06 + oy), "Y")      # 角
    g.ell(w * 0.5, h * 0.64 + oy, w * 0.20, h * 0.12, "W")
    _eyes(g, p, w * 0.33, w * 0.67, h * 0.46 + oy)
    if w >= 12:
        g.px(w * 0.5 - 2 + p.dx * 0.5, h * 0.61 + oy, "P"); g.px(w * 0.5 + 1 + p.dx * 0.5, h * 0.61 + oy, "P")
        g.px(w * 0.20, h * 0.58 + oy, "P"); g.px(w * 0.80 - 1, h * 0.58 + oy, "P")
    _mouth(g, p, w * 0.5, h * 0.67 + oy)
    _feet(g, p, "D")


def draw_dragon(g: Grid, p: Pose, d: int) -> None:
    w, h = g.w, g.h
    oy = -p.bob + p.sunk
    flap = 0.05 if p.step or p.legs == "air" else 0
    for s in (-1, 1):                                          # 翅膀
        g.tri((w * (0.5 + s * 0.22), h * 0.62 + oy), (w * (0.5 + s * 0.50), h * (0.44 - flap) + oy), (w * (0.5 + s * 0.47), h * 0.80 + oy), "D")
    _tail(g, p, d, "T", base=(0.74, 0.86), tip=(0.92, 0.84), thick=0.10)
    _body(g, p, 0.80, 0.26, 0.19)
    for s in (-1, 1):                                          # 角
        g.tri((w * (0.5 + s * 0.30), h * 0.24 + oy), (w * (0.5 + s * 0.36), h * 0.00 + oy), (w * (0.5 + s * 0.14), h * 0.17 + oy), "Y")
    g.ell(w * 0.5, h * 0.42 + oy, w * 0.38, h * 0.30, "B")
    g.tri((w * 0.5 - max(1.2, w * 0.07), h * 0.16 + oy), (w * 0.5 + max(1.2, w * 0.07), h * 0.16 + oy), (w * 0.5, h * 0.02 + oy), "D")
    g.ell(w * 0.5, h * 0.59 + oy, w * 0.23, h * 0.13, "W")
    _eyes(g, p, w * 0.31, w * 0.69, h * 0.40 + oy)
    if w >= 12:
        g.px(w * 0.5 - 2 + p.dx * 0.5, h * 0.54 + oy, "D"); g.px(w * 0.5 + 1 + p.dx * 0.5, h * 0.54 + oy, "D")
    _mouth(g, p, w * 0.5, h * 0.62 + oy)
    if w >= 14 and p.mouth in ("none", "smile"):               # 小虎牙
        g.px(w * 0.5 - 2 + p.dx * 0.5, h * 0.66 + oy, "E")
    _feet(g, p, "D")


SPECIES = {
    "cat": ("貓", "cat", draw_cat, True, ["Bit", "Mochi", "Tama", "Miso", "Kiki", "小橘", "咪咪", "阿喵"]),
    "dog": ("狗", "dog", draw_dog, True, ["Pochi", "Coco", "旺財", "Taro", "Buddy", "小黃", "球球", "阿柴"]),
    "rabbit": ("兔", "rabbit", draw_rabbit, True, ["Momo", "Usagi", "糖糖", "Snow", "Pyon", "小白", "年糕", "跳跳"]),
    "fox": ("狐狸", "fox", draw_fox, True, ["Ember", "Kitsune", "阿狐", "Rusty", "Fuji", "小紅", "狐狸先生", "Sunny"]),
    "panda": ("熊貓", "panda", draw_panda, False, ["Bamboo", "圓圓", "糰子", "Panpan", "Oreo", "黑白", "滾滾", "Mei"]),
    "penguin": ("企鵝", "penguin", draw_penguin, False, ["Pingu", "Waddle", "企企", "Noot", "Frost", "搖搖", "南極", "Tux"]),
    "chick": ("小雞", "chick", draw_chick, True, ["Piyo", "小黃", "Cheep", "咕咕", "Nugget", "毛毛", "啾啾", "Sunny"]),
    "slime": ("史萊姆", "slime", draw_slime, True, ["Jelly", "Blob", "布丁", "Gumi", "Goo", "果凍", "噗噗", "Pudding"]),
    "owl": ("貓頭鷹", "owl", draw_owl, True, ["Hoot", "咕咕", "Luna", "夜夜", "Noctua", "圓眼", "Archie", "呼呼"]),
    "frog": ("青蛙", "frog", draw_frog, True, ["Kero", "呱呱", "Lily", "小荷", "Hops", "蛙蛙", "Pond", "跳豆"]),
    "hamster": ("倉鼠", "hamster", draw_hamster, True, ["Hamu", "瓜子", "Nibbles", "麻糬", "Peanut", "球球", "花生", "Biscuit"]),
    "turtle": ("烏龜", "turtle", draw_turtle, True, ["Shelly", "慢慢", "Turbo", "小綠", "Mossy", "阿龜", "壽司", "Tank"]),
    "unicorn": ("獨角獸", "unicorn", draw_unicorn, True, ["Aurora", "彩虹", "Stella", "雲朵", "Pixie", "星星", "Iris", "棉花糖"]),
    "dragon": ("小龍", "dragon", draw_dragon, True, ["Blaze", "小火", "Draco", "阿龍", "Spark", "嘎嗚", "Ember", "火鍋"]),
}
BASE_COLORS = {
    "cat": {"B": (255, 165, 72), "S": (214, 118, 44), "H": (255, 196, 120), "D": (190, 96, 36), "W": (255, 240, 222), "T": (236, 138, 56), "O": (96, 52, 36)},
    "dog": {"B": (214, 166, 110), "S": (168, 120, 72), "H": (236, 200, 150), "D": (122, 80, 48), "W": (250, 236, 214), "T": (190, 140, 90), "O": (70, 44, 30)},
    "rabbit": {"B": (244, 240, 248), "S": (206, 198, 222), "H": (255, 255, 255), "D": (176, 168, 196), "W": (255, 255, 255), "T": (255, 255, 255), "O": (88, 76, 108)},
    "fox": {"B": (244, 128, 52), "S": (204, 92, 32), "H": (255, 170, 100), "D": (60, 40, 44), "W": (255, 246, 236), "T": (236, 112, 40), "O": (92, 46, 28)},
    "panda": {"B": (250, 250, 250), "S": (214, 214, 222), "H": (255, 255, 255), "D": (44, 44, 56), "W": (250, 250, 250), "T": (44, 44, 56), "O": (24, 24, 36)},
    "penguin": {"B": (66, 92, 150), "S": (44, 64, 112), "H": (98, 128, 190), "D": (40, 56, 100), "W": (250, 250, 255), "T": (44, 64, 112), "O": (16, 24, 52)},
    "chick": {"B": (255, 224, 80), "S": (232, 184, 40), "H": (255, 240, 150), "D": (222, 168, 30), "W": (255, 248, 210), "T": (232, 184, 40), "O": (120, 80, 20), "Y": (255, 150, 40)},
    "slime": {"B": (98, 214, 140), "S": (56, 160, 100), "H": (190, 255, 214), "D": (40, 120, 80), "W": (200, 250, 220), "T": (56, 160, 100), "O": (24, 80, 56)},
    "owl": {"B": (166, 124, 92), "S": (122, 88, 66), "H": (204, 164, 126), "D": (104, 72, 60), "W": (255, 242, 218), "T": (190, 146, 104), "O": (56, 36, 36)},
    "frog": {"B": (126, 208, 92), "S": (82, 160, 62), "H": (184, 240, 140), "D": (58, 122, 52), "W": (246, 255, 220), "T": (82, 160, 62), "O": (28, 66, 34)},
    "hamster": {"B": (246, 188, 112), "S": (208, 142, 70), "H": (255, 218, 160), "D": (164, 102, 52), "W": (255, 250, 240), "T": (224, 160, 86), "O": (92, 54, 34)},
    "turtle": {"B": (156, 214, 142), "S": (106, 170, 102), "H": (204, 242, 186), "D": (110, 78, 48), "W": (250, 240, 196), "T": (176, 128, 74), "O": (48, 52, 34)},
    "unicorn": {"B": (250, 244, 255), "S": (214, 200, 236), "H": (255, 255, 255), "D": (140, 190, 255), "W": (255, 226, 240), "T": (255, 146, 208), "O": (96, 70, 130), "Y": (255, 206, 84)},
    "dragon": {"B": (232, 88, 84), "S": (184, 54, 66), "H": (255, 142, 118), "D": (120, 38, 70), "W": (255, 226, 164), "T": (208, 70, 74), "O": (62, 18, 36), "Y": (255, 214, 120)},
}
SPECIES_ORDER = list(SPECIES)
ALIASES = {**{v[0]: k for k, v in SPECIES.items()}, "貓咪": "cat", "狗狗": "dog", "兔子": "rabbit", "企鵝": "penguin", "雞": "chick", "史萊姆": "slime", "熊": "panda", "鼠": "hamster", "龜": "turtle", "龍": "dragon", "貓頭鷹": "owl"}


def resolve(name: str) -> str | None:
    """「貓」「cat」「Cat」→ cat；認不得回傳 None。"""
    n = name.strip()
    if n.lower() in SPECIES:
        return n.lower()
    return ALIASES.get(n)


def default_name(species: str) -> str:
    return SPECIES.get(species, SPECIES["cat"])[4][0]


def palette(species: str = "cat", color: str = "auto") -> dict[str, tuple[int, int, int]]:
    species = species if species in SPECIES else "cat"
    pal = {**COMMON, **BASE_COLORS[species]}
    if color in SKINS:
        pal.update(SKINS[color][2])
        if species == "panda" and color != "robot":             # 熊貓的身體是 W，換成皮膚的主色才看得出來
            pal["W"] = SKINS[color][2]["B"]
    elif color != "auto" and SPECIES[species][3] and color in TINTS:
        pal.update(TINTS[color])
    return pal


def render(species: str = "cat", state: str = "idle", face: str = "c", direction: int = 1, t: float = 0.0,
           size: str | tuple[int, int] = "medium") -> list[str]:
    """回傳 h 列、每列 w 個字元的像素圖（見檔頭的字母表）。"""
    w, h = SIZES.get(size, SIZES["medium"]) if isinstance(size, str) else size
    species = species if species in SPECIES else "cat"
    g = Grid(w, h)
    SPECIES[species][2](g, Pose(state, face, direction, t, w), direction)
    return g.finish()


def rows_for(size: str) -> int:
    return SIZES.get(size, SIZES["medium"])[1] // 2


__all__ = ["SIZES", "SKINS", "PRICES", "SPECIES", "SPECIES_ORDER", "TINT_LABELS", "render", "palette", "resolve", "default_name", "rows_for"]
