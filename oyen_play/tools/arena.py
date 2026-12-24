"""The racing arena: track, crowd, race buttons, tips and signs. Shapes only; in every list the first item is on top.

oyen.luau moves all of it through the values named in `bind`.
"""
from __future__ import annotations

import math
import random
import re
from collections.abc import Callable

import field
from field import box, node, oval, poly, shape
from rig import Ids

W, H = field.W, field.H
X, Y, ROT, SX, SY = 13, 14, 15, 16, 17
LANES = (640, 552, 480)  # where the feet go: player, second, third. Repeated in oyen.luau
SKEW = 1.3  # the start and finish lines lean this far to the right as they go back
STRIPS = {"track": 1320, "crowd": 1320, "tents": 1500, "verge": 1400}  # widths, repeated in oyen.luau
SPOTS = {"Oyen": 560, "Momo": 810, "Tobi": 1060}  # where they stand to be picked, repeated in oyen.luau
LEVELS = {"Easy": (516, 66, "FF7CC94F"), "Medium": (697, 78, "FF5DB7EE"), "Hard": (872, 60, "FFFF9A4D"), "World class": (1069, 100, "FFE5534F")}  # x, half the width; repeated in oyen.luau
LEVEL_Y = 152
FONT = "930:1"
INK, WHITE, CREAM = "FF5B4A6B", "FFFFFFFF", "FFFFF8EA"
RED, YELLOW, GREEN, BLUE, VIOLET, PINK = "FFF2706B", "FFFFCB4D", "FF7CC94F", "FF5DB7EE", "FFA98BE8", "FFF58BB4"

HOLE = (640, 398, 840, 500)  # the window of the photo: middle and size, repeated in oyen.luau

Bind = Callable[[str, int], str]
Say = Callable[[str], str]


def text(words: str, x: float, y: float, size: float, colour: str = INK, edge: str = "", thick: float = 0, width: float = 0, say: str = "", left: bool = False) -> str:
    """Centred on x, y; with a width it wraps and starts at x instead. say: the binding that changes the words."""
    style = Ids.new()
    rim = f'<Stroke thickness="{thick}" cap="round" join="round" id="{Ids.new()}"><SolidColor colorValue="{edge}" id="{Ids.new()}"/></Stroke>' if thick else ""
    place = f'width="{width}" sizingValue="autoHeight" wrapValue="wrap" originY="0.5"' if width else f'sizingValue="autoWidth" originX="{0 if left else .5}" originY="0.5"'

    def one(paint: str) -> str:
        nonlocal style
        style = Ids.new()
        return (f'<Text x="{x}" y="{y}" {place} name="{words}" id="{Ids.new()}"><TextStylePaint fontSize="{size}" fontAssetId="{FONT}" name="style" id="{style}">{paint}</TextStylePaint>'
                f'<TextValueRun styleId="{style}" text="{words}" name="run" id="{Ids.new()}">{fresh(say)}</TextValueRun></Text>')

    return one(f'<Fill id="{Ids.new()}"><SolidColor colorValue="{colour}" id="{Ids.new()}"/></Fill>') + (one(rim) if thick else "")


def group(name: str, inner: str, x: float = 0, y: float = 0, more: str = "", scale: float = 1) -> str:
    return f'<Node x="{x:.1f}" y="{y:.1f}" scaleX="{scale}" scaleY="{scale}" name="{name}" id="{Ids.new()}">{more}{inner}</Node>'


def fresh(art: str) -> str:
    """A second copy of some art, with ids of its own."""
    return re.sub(r' id="[^"]*"', lambda m: f' id="{Ids.new()}"', art)


def pop(bind: Bind, prop: str, inner: str, x: float = 0, y: float = 0) -> str:
    """Something that pops up and shrinks away: its size is the value."""
    return group(prop, inner, x, y, bind(prop, SX) + bind(prop, SY))


def star(r: float, inner: float = .5, n: int = 5, round_: float = 3) -> str:
    return poly(*[((r if i % 2 == 0 else r * inner) * math.sin(i * math.pi / n), -(r if i % 2 == 0 else r * inner) * math.cos(i * math.pi / n)) for i in range(2 * n)], r=round_)


def checks(x0: float, y0: float, cols: int, rows: int, size: float, lean: float = 0) -> str:
    """The dark squares of a chequered pattern; lean slides each row to the side."""
    out = ""
    for r in range(rows):
        for c in range(cols):
            if (r + c) % 2 == 0:
                a, b = x0 + c * size - lean * r * size, x0 + c * size - lean * (r + 1) * size
                out += poly((a, y0 + r * size), (a + size, y0 + r * size), (b + size, y0 + (r + 1) * size), (b, y0 + (r + 1) * size))
    return out


# ---- the crowd

def ears(kind: str, fur: str, deep: str) -> str:
    if kind == "bunny":
        return shape("ear_in", 0, 0, oval(-12, -104, 6, 24) + oval(12, -104, 6, 24), "FFFFC3D3") + shape("ears", 0, 0, oval(-12, -102, 15, 42) + oval(12, -102, 15, 42), fur)
    if kind == "cat":
        return shape("ears", 0, 0, poly((-27, -72), (-24, -102), (-5, -88), r=4) + poly((27, -72), (24, -102), (5, -88), r=4), fur)
    if kind == "chick":
        return shape("tuft", 0, 0, oval(-5, -95, 9, 16) + oval(4, -97, 9, 18), "FFFFA64D")
    if kind == "frog":
        return shape("bumps", 0, 0, oval(-15, -90, 22, 22) + oval(15, -90, 22, 22), fur)
    if kind == "pig":
        return shape("ears", 0, 0, poly((-27, -76), (-28, -98), (-8, -88), r=5) + poly((27, -76), (28, -98), (8, -88), r=5), deep)
    return shape("ear_in", 0, 0, oval(-21, -88, 9, 9) + oval(21, -88, 9, 9), "FFFFE2C9") + shape("ears", 0, 0, oval(-21, -87, 20, 20) + oval(21, -87, 20, 20), deep)


def muzzle(kind: str) -> str:
    mouth = shape("tongue", 0, 0, oval(0, -50, 8, 5), "FFF58B8B") + shape("mouth", 0, 0, oval(0, -53, 14, 13), "FF8E2B35")
    if kind == "chick":
        return shape("beak", 0, 0, poly((-9, -61), (9, -61), (0, -50), r=3), "FFFFA64D")
    if kind == "pig":
        return shape("holes", 0, 0, oval(-4, -63, 3, 5) + oval(4, -63, 3, 5), "FFC96A80") + shape("snout", 0, 0, oval(0, -63, 20, 13), "FFF9A9BC") + mouth
    return shape("nose", 0, 0, oval(0, -64, 7, 5), INK) + mouth


def held(what: str, colour: str, face: str) -> str:
    """What the right hand waves; the hand is at 0, -36."""
    if what == "flag":
        return shape("cloth", 0, 0, poly((3, -84), (42, -72), (3, -58), r=3), colour) + shape("stick", 0, 0, box(0, -58, 5, 56, 2), "FFFFF3DE")
    if what == "pompom":
        return shape("pompom", 0, 0, "".join(oval(11 * math.cos(a), -46 + 11 * math.sin(a), 17, 17) for a in (i * math.tau / 7 for i in range(7))) + oval(0, -46, 20, 20), colour)
    if what == "sign":
        return group("face", fresh(face), 0, -78, scale=.62) + shape("board", 0, 0, box(0, -78, 58, 50, 9), WHITE) + shape("board_edge", 0, 0, box(0, -78, 66, 58, 12), colour) + shape("stick", 0, 0, box(0, -44, 6, 34, 2), "FFC98F5C")
    if what == "heart":
        return shape("heart", 0, 0, oval(-7, -52, 17, 17) + oval(7, -52, 17, 17) + poly((-15, -49), (15, -49), (0, -32), r=2), colour)
    return ""


def fan(bind: Bind, x: float, y: float, kind: str, fur: str, deep: str, shirt: str, what: str, face: str, beat: int, s: float) -> str:
    arm = shape("arm", 0, 0, box(0, -18, 13, 42, 6), fur)
    right = group("arm_r", held(what, shirt, face) + arm, 24, -34, bind(f"wave{beat}", ROT))
    left = group("arm_l", (held(what, shirt, face) if what == "pompom" else "") + fresh(arm), -24, -34, bind(f"wave{(beat + 1) % 4}", ROT))
    eye_y = -90 if kind == "frog" else -70
    eyes = (shape("glint", 0, 0, oval(-13.5, eye_y - 2, 3, 3) + oval(12.5, eye_y - 2, 3, 3), WHITE) + shape("eyes", 0, 0, oval(-14.5, eye_y, 8, 9) + oval(14.5, eye_y, 8, 9), INK))
    art = (eyes + muzzle(kind) + shape("cheeks", 0, 0, oval(-20, -59, 9, 6) + oval(20, -59, 9, 6), "FFFFA9A9")
           + shape("head", 0, 0, oval(0, -66, 60, 50), fur) + ears(kind, fur, deep) + right + left + shape("shirt", 0, 0, box(0, -14, 48, 62, 18), shirt))
    return group("fan", group("bounce", art, more=bind(f"cheer{beat}", Y)), x, y, scale=s)


KINDS = [("bear", "FFC98F5C", "FFB57B49"), ("bunny", "FFFFF1F5", "FFF3DCE4"), ("frog", "FF8FD16A", "FF78BD52"), ("cat", "FFB7B4C9", "FF9E9AB5"),
         ("chick", "FFFFDC6B", "FFFFC93D"), ("pig", "FFFFC4D0", "FFF7A6B8"), ("bear", "FFFFF8EA", "FF6B5F78"), ("cat", "FF8A7A8F", "FF74657A")]
SHIRTS = (RED, YELLOW, BLUE, GREEN, VIOLET, PINK)
THINGS = ("flag", "pompom", "", "sign", "heart", "", "flag", "sign", "", "pompom")


def crowd(bind: Bind, faces: list[str]) -> Callable[[float], str]:
    def strip(s: float) -> str:
        front, back = "", ""
        for i in range(12):
            k = KINDS[(i * 3 + 1) % 8]
            front += fan(bind, (i + .5) * s / 12, 398, *k, SHIRTS[i % 6], THINGS[i % 10], faces[i % 3], i % 4, 1)
            k = KINDS[(i * 5 + 4) % 8]
            back += fan(bind, (i + 1) * s / 12 - 2, 316, *k, SHIRTS[(i * 5 + 3) % 6], THINGS[(i * 3 + 5) % 10], faces[(i + 1) % 3], (i * 3 + 2) % 4, .86)
        wall = lambda y, h, c: shape("step", s / 2, y, box(0, 0, s + 4, h), c)
        return front + wall(330, 14, "FFB9A6EC") + wall(366, 72, "FFA18BDD") + back + wall(250, 14, "FF9C86D8") + wall(290, 80, "FF8871C9")
    return strip


def bunting(s: float, y: float, sag: float, n: int) -> str:
    """Little flags on a line, each fluttering a moment after the one before."""
    colours, out = (RED, YELLOW, BLUE, GREEN, PINK, WHITE), ""
    for i in range(n):
        u = (i + .5) / n
        x, dy = u * s, sag * 4 * (u * 2 % 1) * (1 - u * 2 % 1)
        n_, art = node("flag", x, y + dy, shape("flag", 0, 0, poly((-15, 0), (15, 0), (0, 30), r=2), colours[i % 6]))
        field.sway(n_, .22, 128, -i * .16)
        out += art
    return out


def balloon(x: float, y: float, a: str, b: str, s: float = 1) -> str:
    n, art = node("balloon", 0, 0, shape("stripe", 0, 0, oval(0, -40, 34, 96), b) + shape("bag", 0, 0, oval(0, -40, 92, 96) + poly((-34, -12), (34, -12), (10, 24), (-10, 24), r=4), a)
                 + shape("basket", 0, 0, box(0, 44, 24, 18, 5), "FFC98F5C") + shape("ropes", 0, 0, box(-9, 30, 2, 18) + box(9, 30, 2, 18), "FFB08A66"))
    field.sway(n, .05, 288, x / 300)
    field.sway(n, 12, 384, x / 300, "y")
    return group("balloon", art, x, y, scale=s)


def tent(x: float, y: float, colour: str, s: float = 1) -> str:
    n, flag = node("flag", 0, -140, shape("flag", 0, 0, poly((0, -10), (30, 0), (0, 10), r=2), YELLOW))
    field.sway(n, .3, 96, x / 200)
    return group("tent", flag + shape("pole", 0, 0, box(0, -130, 4, 44), WHITE)
                 + shape("stripes", 0, 0, poly((-14, -76), (0, -112), (14, -76)) + poly((-74, -76), (-52, -76), (-52, 4), (-74, 4)) + poly((-14, -76), (14, -76), (14, 4), (-14, 4)) + poly((74, -76), (52, -76), (52, 4), (74, 4)), WHITE)
                 + shape("tent", 0, 0, poly((-86, -72), (0, -116), (86, -72), r=4) + box(0, -36, 150, 80, 3), colour), x, y, scale=s)


def tents(bind: Bind) -> Callable[[float], str]:
    return lambda s: (bunting(s, 128, 46, 30) + balloon(.17 * s, 120, RED, YELLOW, .9) + balloon(.56 * s, 90, BLUE, WHITE, .7) + balloon(.83 * s, 150, VIOLET, PINK, 1)
                      + tent(.08 * s, 262, RED, .9) + tent(.40 * s, 262, BLUE, 1.0) + tent(.70 * s, 262, GREEN, .9)
                      + field.tree(.25 * s, 262, .8) + field.tree(.52 * s, 262, .7) + field.tree(.60 * s, 262, .9) + field.tree(.94 * s, 262, .85))


# ---- the track

def paw(x: float, y: float, s: float = 1) -> str:
    return oval(x, y + 4 * s, 17 * s, 14 * s) + "".join(oval(x + a * s, y + b * s, 7 * s, 8 * s) for a, b in ((-10, -5), (-4, -10), (4, -10), (10, -5)))


def track(bind: Bind) -> Callable[[float], str]:
    def strip(s: float) -> str:
        n = 6
        w = s / n
        boards = "".join(shape("board_art", (i + .5) * w, 418, paw(-50, 0) + paw(50, 0) if i % 2 else star(15), WHITE)
                         + shape("board", (i + .5) * w, 418, box(0, 0, w - 8, 40, 8), SHIRTS[i]) for i in range(n))
        dashes = lambda y, h: "".join(box((i + .5) * s / 12, y, 74, h, h / 2) for i in range(12))
        kerb = "".join(box((i + .5) * s / 22, 452, s / 44, 12) for i in range(22))
        kerb_low = "".join(box((i + .5) * s / 22, 688, s / 44, 14) for i in range(22))
        rnd = random.Random(3)
        specks = "".join(oval(rnd.uniform(10, s - 10), rnd.uniform(466, 674), 14, 5) for _ in range(46))
        return (boards + shape("wall", s / 2, 420, box(0, 0, s + 4, 54), "FFFFF3DE") + shape("kerb", 0, 0, kerb + kerb_low, RED) + shape("kerb_white", s / 2, 0, box(0, 452, s + 4, 12) + box(0, 688, s + 4, 14), WHITE)
                + shape("lanes", 0, 0, dashes(510, 6) + dashes(590, 7), "FFFFE9D2") + shape("specks", 0, 0, specks, "FFE99C72") + shape("track", s / 2, 570, box(0, 0, s + 4, 240), "FFF2AD82"))
    return strip


def verge(bind: Bind) -> Callable[[float], str]:
    def strip(s: float) -> str:
        rnd = random.Random(5)
        blades = "".join(field.tuft((i + rnd.uniform(.2, .8)) * s / 22, 714, rnd.uniform(.8, 1.15), "FF5DA63E" if i % 3 else "FF6DB74A") for i in range(22))
        return blades + shape("grass", s / 2, 714, box(0, 0, s + 4, 30), "FF7CC257")
    return strip


def line(bind: Bind, prop: str, words: str, colour: str) -> str:
    """A chequered line over all the lanes, with a sign on a pole at the far side."""
    cell, top = 19, 458
    rows = 12
    ground = shape("checks", 0, 0, checks((LANES[0] - top) * SKEW - 1.5 * cell, top, 3, rows, cell, SKEW), INK)
    x0 = (LANES[0] - top) * SKEW - 1.5 * cell
    x1 = x0 - rows * cell * SKEW
    ground += shape("line", 0, 0, poly((x0, top), (x0 + 3 * cell, top), (x1 + 3 * cell, top + rows * cell), (x1, top + rows * cell)), WHITE)
    px = (LANES[0] - top) * SKEW + 34
    sign = (text(words, px, 352, 34, WHITE) + shape("sign", px, 352, box(0, 0, 176, 56, 16), colour) + shape("sign_edge", px, 352, box(0, 0, 190, 70, 22), WHITE)
            + shape("pole", 0, 0, box(px - 62, 412, 12, 100, 5) + box(px + 62, 412, 12, 100, 5), "FFFFF3DE"))
    return group(prop, sign + ground, more=bind(prop, X))


# ---- buttons and signs

def round_button(bind: Bind, prop: str, x: float, y: float, colour: str, deep: str, icon: str) -> str:
    top = group(f"{prop}_top", icon + shape("face", 0, 0, oval(0, 0, 92, 92), colour), more=bind(prop, Y))
    return group(prop, top + shape("base", 0, 9, oval(0, 0, 92, 92), deep) + shape("ring", 0, 4, oval(0, 0, 108, 114), WHITE), x, y)


def flag_icon() -> str:
    return (shape("dark", 0, 0, "".join(box(-10 + 12 * c, -19 + 11 * r, 12, 11) for r in range(3) for c in range(4) if (r + c) % 2 == 0), INK)
            + shape("cloth", 0, 0, box(8, -8, 50, 35, 3), WHITE) + shape("stick", 0, 0, box(-20, 3, 7, 58, 3), WHITE))


def home_icon() -> str:
    return shape("door", 0, 0, box(0, 13, 13, 20, 4), GREEN) + shape("house", 0, 0, poly((-31, 0), (0, -29), (31, 0), r=4) + box(0, 9, 42, 28, 4), WHITE)


def again_icon() -> str:
    arc = "".join(f'<StraightVertex x="{20 * math.cos(a):.1f}" y="{20 * math.sin(a):.1f}" radius="4" id="{Ids.new()}"/>' for a in (math.radians(d) for d in range(-20, 271, 15)))
    ring = (f'<Shape name="arc" id="{Ids.new()}"><PointsPath isClosed="false" id="{Ids.new()}">{arc}</PointsPath><Stroke thickness="9" cap="round" join="round" id="{Ids.new()}">'
            f'<SolidColor colorValue="{WHITE}" id="{Ids.new()}"/></Stroke></Shape>')
    return shape("tip", 0, 0, poly((-2, -36), (20, -20), (-2, -5), r=3), WHITE) + ring


def pill(words: str, colour: str, deep: str, w: float, h: float, size: float, icon: str = "") -> str:
    return (icon + text(words, 26 if icon else 0, -1, size, WHITE) + shape("face", 0, 0, box(0, 0, w, h, h / 2), colour) + shape("base", 0, 11, box(0, 0, w, h, h / 2), deep)
            + shape("ring", 0, 5, box(0, 0, w + 18, h + 28, h / 2 + 12), WHITE))


def bolt(s: float = 1) -> str:
    return poly((4 * s, -24 * s), (-15 * s, 4 * s), (-2 * s, 4 * s), (-6 * s, 24 * s), (15 * s, -5 * s), (2 * s, -5 * s), r=2)


def bar(bind: Bind, props: list[tuple[str, str]], w: float, h: float, x: float, y: float) -> str:
    """A pill that fills up. Every colour is a full bar that slides behind the pill's outline."""
    mask = Ids.new()
    fills = "".join(group(p, shape("fill", 0, 0, box(0, 0, w, h, h / 2), c), more=bind(p, X)) for p, c in props)
    return group("bar", f'<Shape name="outline" id="{mask}">{box(0, 0, w, h, h / 2)}</Shape><Node name="inside" id="{Ids.new()}">{fills}'
                 + shape("empty", 0, 0, box(0, 0, w, h, h / 2), "FFE6DDEE") + f'<ClippingShape sourceId="{mask}" name="clip" id="{Ids.new()}"/></Node>'
                 + shape("rim", 0, 0, box(0, 0, w + 12, h + 12, h / 2 + 6), WHITE), x, y)


def tips(bind: Bind, arrow: Callable[[float], str], rabbit: str, turtle: str) -> str:
    key = lambda prop, x, turn: group("key", group("top", group("arrow", arrow(turn), scale=.5) + shape("face", 0, 0, oval(0, 0, 44, 44), BLUE), more=bind(prop, Y)) + shape("base", 0, 5, oval(0, 0, 44, 44), "FF3B93CC"), x, 0)
    badge = lambda icon, colour, s=.72: group("icon", icon, scale=s) + shape("badge", 0, 0, oval(0, 0, 66, 66), colour)
    drop = shape("shine", 0, 0, oval(-7, 9, 7, 9), WHITE) + shape("drop", 0, 0, oval(0, 6, 32, 32) + poly((-13, -2), (0, -28), (13, -2), r=2), "FF7CCBF2")
    rows = [(group("keys", key("tipL", -25, math.pi) + key("tipR", 25, 0)), "Tap left, right, left, right to run!"),
            (badge(rabbit, "FFFFB84D"), "Tap faster to run faster. It uses energy!"),
            (badge(turtle, GREEN), "Slow down and your energy fills up."),
            (badge(drop, "FFFFE3EC", .95), "No energy left? Time for a rest!")]
    lines = "".join(group("tip", icon, 78, 104 + 92 * i) + text(words, 142, 104 + 92 * i, 21, width=208) for i, (icon, words) in enumerate(rows))
    return group("tips", text("How to race", 184, 32, 30, WHITE) + shape("head", 184, 31, box(0, 0, 240, 54, 27), VIOLET) + lines
                 + shape("card", 184, 226, box(0, 0, 368, 436, 34), CREAM) + shape("card_edge", 184, 230, box(0, 0, 386, 460, 42), "FFC9B6F2"), 22, 176)


def screen(bind: Bind, say: Say, faces: dict[str, str], arrow, rabbit, turtle) -> str:
    """Everything on top of the race that is not a pet."""
    names = "".join(text(p, x, 662, 28, WHITE) + shape("tag", x, 661, box(0, 0, 132, 44, 22), c) + shape("tag_edge", x, 661, box(0, 0, 144, 56, 28), WHITE) for (p, x), c in zip(SPOTS.items(), (PINK, BLUE, "FFFF9A4D")))
    mark = group("mark", shape("mark", 0, 0, poly((-9, -46), (9, -46), (9, -14), (28, -14), (0, 24), (-28, -14), (-9, -14), r=5), "FFE5304E") + shape("mark_edge", 0, 0, poly((-19, -56), (19, -56), (19, -23), (46, -23), (0, 38), (-46, -23), (-19, -23), r=9), WHITE)
                 + shape("mark_dark", 0, 0, poly((-24, -61), (24, -61), (24, -28), (56, -28), (0, 46), (-56, -28), (-24, -28), r=12), "FF4A2F6B"), more=bind("markX", X) + bind("markY", Y) + bind("mark", SX) + bind("mark", SY))
    ribbon = lambda words, w, c: text(words, 0, -2, 46, WHITE) + shape("ribbon", 0, 0, box(0, 0, w, 76, 24), c) + shape("ribbon_edge", 0, 0, box(0, 0, w + 18, 94, 32), WHITE)
    pick = pop(bind, "pickUi", tips(bind, arrow, rabbit, turtle) + group("title", ribbon("Pick your racer!", 460, PINK), 810, 60) + levels(bind) + mark + names)

    heads = "".join(group(f"head{p}", group("face", fresh(f), scale=.72) + shape("chip", 0, 0, oval(0, 0, 56, 56), WHITE), y=40, more=bind(f"head{p}", X)) for p, f in faces.items())
    mine = "".join(group(f"me{p}", fresh(f), more=bind(f"me{p}", SX) + bind(f"me{p}", SY)) for p, f in faces.items())
    me = group("headMe", group("face", mine, scale=.8) + shape("chip", 0, 0, oval(0, 0, 58, 58), WHITE) + shape("ring", 0, 0, oval(0, 0, 70, 70), YELLOW) + shape("point", 0, 0, poly((-12, 30), (12, 30), (0, 48), r=3), YELLOW), y=40, more=bind("headMe", X))
    finish = group("flag", flag_icon(), 966, 38, scale=.7) + shape("flag_chip", 960, 40, oval(0, 0, 54, 54), GREEN)
    hud = group("hud", finish + me + heads + shape("marks", 0, 0, "".join(oval(330 + 155 * k, 40, 12, 12) for k in (1, 2, 3)), WHITE) + shape("road", 640, 40, box(0, 0, 640, 14, 7), "FFFFD9BE") + shape("road_edge", 640, 40, box(0, 0, 660, 34, 17), WHITE), more=bind("hudY", Y))
    energy = (group("bolt", shape("bolt", 0, 0, bolt(1), YELLOW) + shape("bolt_chip", 0, 0, oval(0, 0, 62, 62), VIOLET) + shape("bolt_edge", 0, 0, oval(0, 0, 74, 74), WHITE), 382, 668)
              + bar(bind, [("energy", GREEN), ("energyMid", YELLOW), ("energyLow", RED)], 500, 30, 652, 668))
    blue = (BLUE, "FF3B93CC")
    pads = round_button(bind, "tapL", 104, 634, *blue, arrow(math.pi)) + round_button(bind, "tapR", 1176, 634, *blue, arrow(0))
    low = group("low", energy + pads, more=bind("lowY", Y))

    play = pop(bind, "playUi", pill("PLAY", GREEN, "FF5AA534", 270, 104, 58, group("go", shape("go", 0, 0, poly((-16, -24), (24, 0), (-16, 24), r=6), WHITE), -84, 0)), 900, 350)
    count = "".join(pop(bind, f"count{n}", text(w, 0, 0, s, c, WHITE, 34), 900, 330) for n, w, s, c in (("3", "3", 250, RED), ("2", "2", 250, "FFFF9A4D"), ("1", "1", 250, BLUE), ("Go", "GO!", 230, GREEN)))
    titles = "".join(pop(bind, f"title{n}", ribbon(w, 420, c), 640, 72) for n, w, c in (("You", "You win!", GREEN), ("Oyen", "Oyen wins!", PINK), ("Momo", "Momo wins!", BLUE), ("Tobi", "Tobi wins!", "FFFF9A4D")))
    end = pop(bind, "endUi", round_button(bind, "again", 0, 0, "FFFFB84D", "FFE09427", again_icon()), 1176, 634)
    home = round_button(bind, "home", 84, 84, GREEN, "FF5AA534", home_icon())
    on, off = sound_icon()
    speaker = round_button(bind, "sound", 206, 84, VIOLET, "FF8767C9", "".join(group(n, i, more=bind(n, SX) + bind(n, SY)) for n, i in (("soundOn", on), ("soundOff", off))))
    return photo_frame(bind, say, faces) + count + play + titles + times(bind, say) + end + home + speaker + board(bind, say, faces) + pick + hud + low


# ---- times

def board(bind: Bind, say: Say, faces: dict[str, str]) -> str:
    """The clock of every racer, best on top: his time, and how far behind he was at the last mark."""
    rows = "".join(group(f"row{p}", group("face", fresh(f), -94, 0, scale=.56) + text("0.0", -66, 0, 25, left=True, say=say(f"time{p}")) + text("", 76, 0, 18, "FFE5304E", say=say(f"gap{p}")),
                         more=bind(f"row{p}", Y)) for p, f in faces.items())
    mine = group("rowMe", shape("mine", 0, 0, box(0, 0, 232, 44, 22), "FFFFE9A8"), more=bind("rowMe", Y))
    return group("board", group("rows", rows + mine + shape("card", 0, 0, box(0, 0, 248, 156, 26), CREAM) + shape("card_edge", 0, 2, box(0, 0, 264, 174, 34), VIOLET), 1138, 98), more=bind("boardX", X))


def times(bind: Bind, say: Say) -> str:
    """Under each of the three when it is over: his place and his time."""
    out = ""
    for i, (x, y, s, c) in enumerate(((640, 678, 1.1, "FFFFC52E"), (262, 636, .95, "FFB9C3D6"), (1000, 636, .95, "FFE0A06A")), 1):
        out += pop(bind, f"slot{i}", group("size", text(str(i), -62, -1, 27, WHITE) + shape("medal", -62, 0, oval(0, 0, 42, 42), c) + text("0.00", 20, -1, 30, say=say(f"finish{i}"))
                                           + shape("tag", 0, 0, box(0, 0, 178, 52, 26), WHITE) + shape("tag_edge", 0, 2, box(0, 0, 192, 68, 34), c), scale=s), x, y)
    return out


# ---- the photo finish

def ring_of(outer: str, inner: str, colour: str) -> str:
    return (f'<Shape name="surround" id="{Ids.new()}">{outer}{inner}<Fill fillRule="evenOdd" id="{Ids.new()}"><SolidColor colorValue="{colour}" id="{Ids.new()}"/></Fill></Shape>')


def photo_frame(bind: Bind, say: Say, faces: dict[str, str]) -> str:
    """A camera frame that closes in on the finish, with a shutter behind it. All of it covers the pets."""
    x, y, w, h = HOLE
    rnd = random.Random(9)
    stars = ""
    for i in range(17):
        for j in range(9):
            px, py = -800 + 100 * i + 50 * (j % 2), -440 + 110 * j
            if abs(px) > w / 2 + 40 or abs(py) > h / 2 + 40:
                stars += group("star", shape("star", 0, 0, star(17), "FFB9A0F0"), px, py, "", rnd.uniform(.7, 1.15))
    brackets = "".join(poly((a * (w / 2 - 18), b * (h / 2 - 18)), (a * (w / 2 - 78), b * (h / 2 - 18)), (a * (w / 2 - 78), b * (h / 2 - 28)), (a * (w / 2 - 28), b * (h / 2 - 28)), (a * (w / 2 - 28), b * (h / 2 - 78)), (a * (w / 2 - 18), b * (h / 2 - 78)), r=3)
                       for a in (-1, 1) for b in (-1, 1))
    frame = group("frame", shape("brackets", 0, 0, brackets, WHITE) + ring_of(box(0, 0, w + 34, h + 34, 44), box(0, 0, w, h, 30), WHITE) + ring_of(box(0, 0, w + 54, h + 54, 54), box(0, 0, w + 20, h + 20, 40), YELLOW)
                  + stars + ring_of(box(0, 0, 1900, 1500), box(0, 0, w + 20, h + 20, 40), VIOLET), x, y, bind("frame", SX) + bind("frame", SY))
    blades = "".join(group(n, shape("rim", 0, e * 122, box(0, 0, w + 30, 12), "FFC9B6F2") + shape("blade", 0, 0, box(0, 0, w + 30, h / 2 + 6), WHITE), x, 0, bind(n, Y)) for n, e in (("bladeT", 1), ("bladeB", -1)))
    title = pop(bind, "photoUi", text("Photo finish!", 0, -2, 46, WHITE) + shape("ribbon", 0, 0, box(0, 0, 400, 74, 24), PINK) + shape("ribbon_edge", 0, 0, box(0, 0, 418, 92, 32), WHITE), 640, 66)
    who = "".join(group(f"won{p}", fresh(f), more=bind(f"won{p}", SX) + bind(f"won{p}", SY)) for p, f in faces.items())
    time = pop(bind, "photoTime", group("face", who, -78, 0, scale=.8) + text("0.00", 24, -1, 36, say=say("finish1")) + shape("tag", 0, 0, box(0, 0, 226, 58, 29), WHITE) + shape("tag_edge", 0, 2, box(0, 0, 242, 76, 38), YELLOW), 640, 668)
    return title + time + frame + blades


def rays(x: float, y: float, colour: str, n: int = 12) -> str:
    out = "".join(poly((0, 0), (900 * math.cos(a - .13), 900 * math.sin(a - .13)), (900 * math.cos(a + .13), 900 * math.sin(a + .13))) for a in (i * math.tau / n for i in range(n)))
    node_, art = node("rays", x, y, shape("rays", 0, 0, out, colour))
    field.raw(node_, "rotation", (0, 0, "linear"), (field.LOOP, 2 * math.tau / 4, "hold"))  # n is a multiple of 4: a quarter turn looks the same
    return art


def photo_views(bind: Bind, faces: list[str]) -> str:
    """What stands behind the pets in the second and third picture. The first one is the race itself."""
    def people(places: list[tuple[float, float, float]]) -> str:
        return "".join(fan(bind, x, y, *KINDS[(3 * i + 1) % 8], SHIRTS[i % 6], THINGS[i % 10], faces[i % 3], i % 4, s) for i, (x, y, s) in enumerate(places))

    sky = lambda: shape("sky", 640, 400, box(0, 0, 900, 560), "FFA9DDF8")
    track_ = "FFF2AD82"
    # from the side of the line, close by
    cell = 34
    line_ = group("line", shape("checks", 0, 0, checks(860, 520, 3, 5, cell, 1.5), INK) + shape("line", 0, 0, poly((860, 520), (962, 520), (962 - 7.5 * cell, 520 + 5 * cell), (860 - 7.5 * cell, 520 + 5 * cell)), WHITE))
    post = (text("FINISH", 938, 232, 40, WHITE) + shape("sign", 938, 232, box(0, 0, 210, 70, 18), RED) + shape("sign_edge", 938, 232, box(0, 0, 228, 88, 26), WHITE)
            + shape("pole", 0, 0, box(866, 400, 14, 270, 6) + box(1010, 400, 14, 270, 6), "FFFFF3DE"))
    close = (line_ + post + shape("dashes", 0, 0, "".join(box(250 + 170 * i, 556, 100, 9, 4) for i in range(6)), "FFFFE9D2") + shape("track", 640, 600, box(0, 0, 900, 180), track_)
             + shape("kerb", 640, 508, box(0, 0, 900, 14), WHITE) + shape("rail", 640, 482, box(0, 0, 900, 44), "FFFFF3DE")
             + people([(262 + 108 * i, 478, 1.15) for i in range(8)]) + shape("stand", 640, 440, box(0, 0, 900, 110), "FFA18BDD") + shape("stand_top", 640, 384, box(0, 0, 900, 12), "FFB9A6EC") + rays(640, 380, "FFC4E9FB") + sky())
    # from the front: he runs towards us, under the arch
    arch = (text("FINISH", 640, 204, 50, WHITE) + shape("dark", 0, 0, checks(272, 236, 46, 2, 16), INK) + shape("light", 640, 252, box(0, 0, 740, 32), WHITE)
            + shape("banner", 640, 206, box(0, 0, 740, 92, 18), RED) + shape("banner_edge", 640, 210, box(0, 0, 760, 116, 26), WHITE) + shape("poles", 0, 0, box(284, 400, 26, 330, 10) + box(996, 400, 26, 330, 10), "FFFFF3DE"))
    lanes = shape("lanes", 0, 0, poly((586, 452), (590, 452), (420, 680), (404, 680)) + poly((690, 452), (694, 452), (876, 680), (860, 680)), "FFFFE9D2")
    spread = lambda y: 34 + (y - 452) * 2.05  # half the width of the track at this height
    dark, y0, h0, n = "", 596, 22, 16
    for r in range(2):
        a, b = y0 + r * h0, y0 + (r + 1) * h0
        for c in range(n):
            if (r + c) % 2 == 0:
                u, v = 2 * c / n - 1, 2 * (c + 1) / n - 1
                dark += poly((640 + u * (spread(a) + 70), a), (640 + v * (spread(a) + 70), a), (640 + v * (spread(b) + 70), b), (640 + u * (spread(b) + 70), b))
    ends = [(640 + e * (spread(y) + 70), y) for e, y in ((-1, y0), (1, y0), (1, y0 + 2 * h0), (-1, y0 + 2 * h0))]
    front = (arch + shape("checks", 0, 0, dark, INK) + shape("line", 0, 0, poly(*ends), WHITE) + lanes
             + shape("track", 0, 0, poly((640 - spread(452) - 70, 452), (640 + spread(452) + 70, 452), (640 + spread(690) + 70, 690), (640 - spread(690) - 70, 690)), track_)
             + people([(238, 640, 1.3), (330, 560, 1.05), (412, 508, .8), (480, 474, .6), (1042, 640, 1.3), (950, 560, 1.05), (868, 508, .8), (800, 474, .6)])
             + shape("grass", 640, 570, box(0, 0, 900, 240), "FF8ACB63") + shape("hill", 0, 0, oval(400, 480, 520, 130) + oval(890, 480, 520, 150), "FFA3D97C") + rays(640, 330, "FFC4E9FB") + sky())
    return pop(bind, "view2", close) + pop(bind, "view3", front)


def levels(bind: Bind) -> str:
    """How fast the others are. A yellow ring shows the one chosen."""
    out = ""
    for i, (words, (x, half, colour)) in enumerate(LEVELS.items(), 1):
        w = 2 * half
        top = group("top", text(words, 0, -1, 25, WHITE) + shape("face", 0, 0, box(0, 0, w, 48, 24), colour), more=bind(f"level{i}", Y))
        ring = group("ring", shape("ring", 0, 3, box(0, 0, w + 24, 78, 39), YELLOW), more=bind(f"ring{i}", SX) + bind(f"ring{i}", SY))
        out += group(words, top + shape("base", 0, 6, box(0, 0, w, 48, 24), INK) + shape("edge", 0, 3, box(0, 0, w + 10, 64, 32), WHITE) + ring, x, LEVEL_Y)
    return out


def sound_icon() -> tuple[str, str]:
    speaker = lambda: shape("speaker", 0, 0, poly((-27, -9), (-15, -9), (0, -23), (0, 23), (-15, 9), (-27, 9), r=3), WHITE)
    wave = lambda r_: (f'<Shape x="3" name="wave" id="{Ids.new()}"><PointsPath isClosed="false" id="{Ids.new()}">'
                       + "".join(f'<StraightVertex x="{r_ * math.cos(a):.1f}" y="{r_ * math.sin(a):.1f}" radius="4" id="{Ids.new()}"/>' for a in (math.radians(d) for d in range(-50, 51, 20)))
                       + f'</PointsPath><Stroke thickness="6" cap="round" join="round" id="{Ids.new()}"><SolidColor colorValue="{WHITE}" id="{Ids.new()}"/></Stroke></Shape>')
    cross = shape("cross", 18, 0, poly((-11, -7), (-7, -11), (0, -4), (7, -11), (11, -7), (4, 0), (11, 7), (7, 11), (0, 4), (-7, 11), (-11, 7), (-4, 0)), WHITE)
    return wave(11) + wave(23) + speaker(), cross + speaker()


def blimp() -> str:
    """Crosses the sky with a banner. It is out of sight when it starts again."""
    tail = shape("fins", 0, 0, poly((60, -8), (98, -34), (92, 0), (98, 34), (60, 8), r=5), YELLOW)
    prop, blades = node("propeller", 101, 0, shape("blades", 0, 0, oval(0, -11, 7, 24) + oval(0, 11, 7, 24), WHITE))
    field.raw(prop, "rotation", (0, 0, "linear"), (field.LOOP, 40 * math.tau, "hold"))
    banner, cloth = node("banner", 116, 0, text("GO! GO! GO!", 118, 0, 27, WHITE) + shape("banner", 118, 0, box(0, 0, 208, 46, 10), PINK) + shape("rope", 8, 0, box(0, 0, 26, 4), WHITE))
    field.sway(banner, .05, 144, 0)
    n, art = node("blimp", 0, 0, blades + shape("shine", -20, -17, oval(0, 0, 70, 11), "FFF89C97") + shape("stripe", 0, 0, oval(0, 0, 150, 18), WHITE) + shape("hull", 0, 0, oval(0, 0, 160, 68), RED)
                  + shape("cabin", -8, 36, box(0, 0, 46, 20, 8), VIOLET) + tail + cloth)
    field.sway(n, 8, 288, 0, "y")
    fly, all_ = node("flight", 1420, 128, group("size", art, scale=.8))
    field.raw(fly, "x", (0, 1420, "linear"), (field.LOOP, -420, "hold"))
    return all_


def beam(bottom: float, top: float, height: float, lean: float, colour: str) -> str:
    """A shaft of light: strong at the foot, gone at the top."""
    return (f'<Shape name="beam" id="{Ids.new()}">{poly((-bottom, 0), (bottom, 0), (top + lean, -height), (-top + lean, -height))}<Fill id="{Ids.new()}">'
            f'<LinearGradient startX="0" startY="0" endX="0" endY="{-height}" name="light" id="{Ids.new()}"><GradientStop colorValue="F0{colour}" position="0" id="{Ids.new()}"/>'
            f'<GradientStop colorValue="8C{colour}" position="0.45" id="{Ids.new()}"/><GradientStop colorValue="00{colour}" position="1" id="{Ids.new()}"/></LinearGradient></Fill></Shape>')


def glow(bind: Bind) -> str:
    """Light that rises out of the disc under the pet that is marked. The shafts grow and shrink in turn, rings climb through them."""
    shafts = "".join(group(f"shaft{k}", beam(b, t, h, l, c), x, 0, bind(f"glow{k % 3}", SY)) for k, (x, b, t, h, l, c) in enumerate((
        (-62, 13, 21, 300, -34, "FFF6C2"), (0, 15, 26, 370, 0, "FFFFFF"), (62, 13, 21, 300, 34, "FFF6C2"), (-32, 11, 18, 350, -16, "FFE27A"), (32, 11, 18, 330, 16, "FFE27A"))))
    hoop = lambda: ring_of(oval(0, 0, 216, 52), oval(0, 0, 190, 38), "FFFFF3B0")
    hoops = "".join(group(f"hoop{k}", hoop(), 0, 0, bind(f"hoopY{k}", Y) + bind(f"hoop{k}", SX) + bind(f"hoop{k}", SY)) for k in range(3))
    disc = shape("core", 0, 0, oval(0, 0, 150, 34), "FFFFFDEB") + shape("gold", 0, 0, oval(0, 0, 194, 48), "FFFFD84D") + shape("edge", 0, 2, oval(0, 0, 226, 66), WHITE)
    art = shafts + hoops + beam(92, 128, 400, 0, "FFEFA0") + disc
    return group("glow", art, 0, 596, bind("markX", X) + bind("glow", SX) + bind("glow", SY))


def spots(bind: Bind) -> str:
    """Coloured discs under the three while they wait to be picked."""
    return pop(bind, "pickFloor", "".join(shape("disc", x, 596, oval(0, 0, 176, 42), c) + shape("disc_edge", x, 598, oval(0, 0, 204, 56), WHITE) for x, c in zip(SPOTS.values(), ("FFFFD3E3", "FFCDEBFC", "FFFFDDBF"))))


def curtain(bind: Bind) -> str:
    """A big chequered flag that sweeps over the screen while the place changes behind it."""
    cell, rows = 90, 8
    cols, lean = 20, .3
    w = cols * cell
    dark = shape("checks", 0, 0, checks(-w / 2 + 108, 0, cols, rows, cell, lean), INK)
    body = shape("cloth", 0, 0, poly((-w / 2 + 108, 0), (w / 2 + 108, 0), (w / 2 + 108 - lean * 720, 720), (-w / 2 + 108 - lean * 720, 720)), WHITE)
    edge = shape("edge", 0, 0, poly((-w / 2 + 78, 0), (w / 2 + 138, 0), (w / 2 + 138 - lean * 720, 720), (-w / 2 + 78 - lean * 720, 720)), YELLOW)
    return group("curtain", dark + body + edge, more=bind("curtain", X))
