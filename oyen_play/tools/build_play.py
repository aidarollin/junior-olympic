"""Builds scene.rml: Oyen, Momo and Tobi to play with. oyen.luau decides every pose; this file wires it to the three rigs.

    python3 tools/build_play.py

The field is for free play, the arena (arena.py) for the race. Every pet has its own values, so all three can move at once.

Reuses the rig, the no-fade pass and the field from ../oyen_adventure and ../oyen_run_slide.
"""
from __future__ import annotations

import math
import re
import sys
from concurrent.futures import ProcessPoolExecutor
import xml.etree.ElementTree as ET
from collections.abc import Callable
from pathlib import Path

PROJ = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJ.parent / "oyen_adventure" / "tools"))

import build_adventure as adv  # noqa: E402
import field  # noqa: E402
import arena  # noqa: E402
import rim  # noqa: E402
import sounds  # noqa: E402
from rig import (ARM_FAR, ARM_NEAR, BOBN, ELBOW_FAR, ELBOW_NEAR, EYES_X, HIP_FAR, HIP_NEAR, JOY_BODY, JOY_HEAD, JUMP, LEAN, LEG_FAR, LEG_NEAR,  # noqa: E402
                 MOUTH, MOUTH_TO, NOD, RUN_SLIDE, SHADOW, TAIL, TRAVEL, Ids, NoFade, stance, sub1, timeline, tracks)

W, H, FEET = field.W, field.H, field.FEET
GREEN, RED = arena.GREEN, arena.RED
VM, SCRIPT, BRAIN = "50:1628", "920:1", "920:2"
X, Y, ROT, SX, SY, JOY, TIME, MIX, THICK = 13, 14, 15, 16, 17, 299, 202, 200, 47  # property keys
FRIENDS = {"Momo": 10000, "Tobi": 20000}  # added to every id of that rig, as all three use the same ones
PETS = {"Oyen": TRAVEL, "Momo": "923:1", "Tobi": "923:2"}  # same order as in oyen.luau
SHOWN = {"Oyen": "923:21", "Momo": "923:22", "Tobi": "923:23"}  # the Solo that shows a pet or nothing
RULES = {"Oyen": "923:31", "Momo": "923:32", "Tobi": "923:33"}  # who is drawn in front
LEAD, REST = "923:41", {"Oyen": "923:42", "Momo": "923:43", "Tobi": "923:44"}  # empty shapes on the stage: in front of all, or in his own place

# name the script writes -> what it moves
BINDS = {
    "yaw": [(JOY_BODY, JOY)], "headYaw": [(JOY_HEAD, JOY)],
    "legRx": [(LEG_NEAR, X)], "legRy": [(LEG_NEAR, Y)], "hipR": [(HIP_NEAR, ROT)],
    "legLx": [(LEG_FAR, X)], "legLy": [(LEG_FAR, Y)], "hipL": [(HIP_FAR, ROT)],
    "kneeR": [(stance.JOINT["R"], ROT)], "kneeL": [(stance.JOINT["L"], ROT)], "bobX": [(BOBN, X)], "legLine": [(i, THICK) for s in "RL" for i in stance.LEG_LINE[s]],
    "swingR": [(i, ROT) for i in ARM_NEAR], "swingL": [(i, ROT) for i in ARM_FAR],
    "bendR": [(i, ROT) for i in ELBOW_NEAR], "bendL": [(i, ROT) for i in ELBOW_FAR],
    "tail": [(TAIL, ROT)], "bob": [(BOBN, Y)], "jump": [(JUMP, Y)], "lean": [(LEAN, ROT)], "shadow": [(SHADOW, SX), (SHADOW, SY)],
    "mouth": [(MOUTH, TIME)], "mouthTo": [(MOUTH_TO, TIME)], "mouthMix": [(MOUTH_TO, MIX)],
    "starR": [("403:1", ROT), ("403:3", ROT)], "starL": [("403:2", ROT), ("403:4", ROT)],
    **{n: [(stance.SWITCH[s], JOY)] for n, s in (("looseR", "loose_R"), ("looseL", "loose_L"), ("tuckLegs", "tuck_legs"), ("tuckR", "tuck_R"), ("tuckL", "tuck_L"))},
    "pitch": [("903:31", TIME)], "wink": [("903:32", TIME)], "winkOn": [("903:32", MIX)], "cross": [("903:33", MIX)], "nod": [(NOD, TIME)], "eyesX": [(EYES_X, TIME)], "eyesY": [(adv.EYES_Y, TIME)],
    "lids": [(adv.LIDS, TIME)], "sleep": [(adv.SLEEP, TIME)], "shut": [(adv.SHUT, MIX)],
}

FRIEND_BINDS = {"blink": [("210:8", MIX)]}  # their blink gives way to a lid that is already down
START = {"blink": 1, "bob": 518, "bobX": 218.59, "jump": 518, "shadow": 1, "pitch": .5, "nod": .5, "eyesX": .5, "eyesY": .5, "sleep": 1, "isRun": 0, "isWalk": 1, "nextMomo": 1, "atX": adv.CENTRE - adv.RIG_X, "atY": FEET - adv.RIG_FEET, "size": 1, "shown_Oyen": 1, "curtain": -3000, "soundOn": 1}
LAYERS = {"front": 1700, "middle": 1900, "back": 1500, "ridge": 900, **arena.STRIPS}  # strip widths, repeated in oyen.luau
BUTTONS = {"goLeft": (104, 640), "goRight": (222, 640), "pace": (940, 640), "slide": (1058, 640), "hop": (1176, 640), "swap": (84, 84), "toRace": (206, 84), "sound": (328, 84)}  # repeated in oyen.luau
props: dict[str, str] = {}
words: dict[str, str] = {}  # values that are text


def prop(name: str) -> str:
    return props.setdefault(name, f"921:{len(props) + 1}")


def bind(name: str, key: int) -> str:
    return f'<DataBindContext sourcePathIds="{VM}-{prop(name)}" propertyKey="{key}" id="{Ids.new()}"/>'


def say(name: str) -> str:
    """Ties some text to a value of the script."""
    return f'<DataBindContext sourcePathIds="{VM}-{words.setdefault(name, f"926:{len(words) + 1}")}" propertyKey="268" id="{Ids.new()}"/>'


def layer(name: str, art) -> str:
    s = LAYERS[name]
    copies = "".join(f'<Node x="{i * s}" name="strip" id="{Ids.new()}">{art(s)}</Node>' for i in range(math.ceil(W / s) + 1))
    return f'<Node name="{name}_layer" id="{Ids.new()}">{bind(name, X)}{copies}</Node>'


# ---- buttons: round, chunky, no words

def arrow(turn: float) -> str:
    return (f'<Node rotation="{turn}" name="arrow" id="{Ids.new()}">'
            + field.shape("arrow", 0, 0, field.poly((-22, -8), (0, -8), (0, -25), (27, 0), (0, 25), (0, 8), (-22, 8), r=4), "FFFFFFFF") + "</Node>")


def rabbit() -> str:
    return (field.shape("eye", 13, -3, field.oval(0, 0, 5, 6), "FF6B5A52")
            + field.shape("rabbit", 0, 0, field.oval(-4, 10, 42, 27) + field.oval(13, -1, 26, 23) + field.oval(-24, 8, 12, 12)
                          + field.oval(10, -20, 9, 28) + field.oval(0, -17, 9, 26) + field.oval(-12, 21, 22, 9) + field.oval(13, 21, 16, 8), "FFFFFFFF"))


def turtle() -> str:
    return (field.shape("eye", 26, -4, field.oval(0, 0, 5, 6), "FF6B5A52")
            + field.shape("shell_marks", 0, 0, field.oval(-15, 0, 9, 9) + field.oval(-3, -9, 9, 9) + field.oval(8, 1, 9, 9), "FFE9A33B")
            + field.shape("turtle", 0, 0, field.poly((-28, 10), (-24, -10), (-3, -21), (17, -10), (21, 10), r=10) + field.oval(24, -1, 19, 18)
                          + field.oval(-16, 15, 14, 13) + field.oval(11, 15, 14, 13), "FFFFFFFF"))


def faces() -> dict[str, str]:
    """The three heads, for the button that swaps them."""
    dark = "FF4A3B36"
    eyes = lambda y=2: field.shape("eyes", 0, 0, field.oval(-10, y, 8, 10) + field.oval(10, y, 8, 10), dark)
    return {
        "Oyen": eyes() + field.shape("glass", 0, 0, field.oval(-11, 2, 20, 20) + field.oval(11, 2, 20, 20), "FFFFFFFF")
        + field.shape("frame", 0, 0, field.oval(-11, 2, 26, 26) + field.oval(11, 2, 26, 26), "FFC9962E")
        + field.shape("patch", 0, 0, field.oval(13, -13, 32, 20) + field.poly((8, -14), (22, -33), (29, -8), r=4), "FFFFB957")
        + field.shape("head", 0, 0, field.oval(0, 3, 62, 48) + field.poly((-29, -6), (-23, -33), (-7, -15), r=4), "FFFEF9F1"),
        "Momo": eyes(0) + field.shape("whites", 0, 0, field.oval(-10, -1, 18, 20) + field.oval(10, -1, 18, 20), "FFFFFFFF")
        + field.shape("mask", 0, 0, field.oval(-11, -1, 26, 28) + field.oval(11, -1, 26, 28) + field.oval(0, 14, 40, 22), "FFF4DEC4")
        + field.shape("head", 0, 0, field.oval(0, 2, 56, 50) + field.oval(-6, -24, 18, 12), "FF9D6F50")
        + field.shape("ears_in", 0, 0, field.oval(-31, 1, 12, 14) + field.oval(31, 1, 12, 14), "FFFCE1C0") + field.shape("ears", 0, 0, field.oval(-30, 1, 24, 26) + field.oval(30, 1, 24, 26), "FF8A5D3F"),
        "Tobi": eyes(0) + field.shape("whites", 0, 0, field.oval(-10, -1, 18, 20) + field.oval(10, -1, 18, 20), "FFFFFFFF")
        + field.shape("muzzle", 0, 0, field.oval(0, 14, 48, 22), "FFFFF2E3")
        + field.shape("stripes", 0, 0, field.box(-8, -18, 5, 12, 2) + field.box(0, -17, 5, 15, 2) + field.box(8, -18, 5, 12, 2) + field.box(-26, 3, 10, 4, 2) + field.box(26, 3, 10, 4, 2), "FF4F3029")
        + field.shape("head", 0, 0, field.oval(0, 2, 60, 50), "FFFF8940") + field.shape("ears_in", 0, 0, field.oval(-21, -20, 12, 12) + field.oval(21, -20, 12, 12), "FFFFF2E3")
        + field.shape("ears", 0, 0, field.oval(-21, -20, 24, 24) + field.oval(21, -20, 24, 24), "FFFC8D47"),
    }


def button(name: str, colour: str, deep: str, icon: str) -> str:
    x, y = BUTTONS[name]
    top = (f'<Node name="{name}_top" id="{Ids.new()}">{bind(name, Y)}{icon}' + field.shape("face", 0, 0, field.oval(0, 0, 92, 92), colour) + "</Node>")
    return (f'<Node x="{x}" y="{y}" name="{name}" id="{Ids.new()}">{top}' + field.shape("base", 0, 9, field.oval(0, 0, 92, 92), deep)
            + field.shape("ring", 0, 4, field.oval(0, 0, 108, 114), "FFFFFFFF") + "</Node>")


def switch(name: str, icon: str) -> str:
    return f'<Node name="{name}" id="{Ids.new()}">{bind(name, SX)}{bind(name, SY)}{icon}</Node>'


def buttons() -> str:
    violet = ("FFA98BE8", "FF8767C9")
    blue, orange, green, pink = ("FF5DB7EE", "FF3B93CC"), ("FFFFB84D", "FFE09427"), ("FF7CC94F", "FF5AA534"), ("FFF58BB4", "FFD56790")
    return (button("goLeft", *blue, arrow(math.pi)) + button("goRight", *blue, arrow(0))
            + button("pace", *orange, switch("isRun", rabbit()) + switch("isWalk", turtle()))
            + button("slide", *pink, arrow(math.pi / 2)) + button("hop", *green, arrow(-math.pi / 2))
            + button("sound", *violet, "".join(switch(n, i) for n, i in zip(("soundOn", "soundOff"), arena.sound_icon())))
            + button("toRace", "FFF2706B", "FFCF524E", arena.flag_icon()) + button("swap", *violet, "".join(switch(f"next{p}", f) for p, f in faces().items())))


def wire(rig: str, pet: str, name_of=lambda i: i, more={}) -> str:
    """Ties the script's values to one rig."""
    for name, targets in {**BINDS, **more}.items():
        for obj, k in targets:
            def put(m, b=bind(f"{name}_{pet}", k)):
                return f"{m[1]}>{b}</{m[2]}>" if m[3] else f"{m[1]}>{b}"
            rig = sub1(rf'(<(\w+) (?:[^<>]* )?id="{name_of(obj)}"[^<>/]*?)\s*(/)?>', put, rig)
    return rig


def lid_player(rig: str, nod: str) -> str:
    return sub1(rf'(<NestedRemapAnimation [^>]*id="{nod}"\s*/>)', lambda m: m[1] + f'<NestedRemapAnimation animationId="903:1" name="lids" id="{adv.LIDS}"/>', rig)


def clean(job: tuple[str, str, str]) -> str:
    return NoFade(*job).run()


def friend(pet: str, pool: ProcessPoolExecutor) -> Callable[[], dict[str, str]]:
    """Momo or Tobi: the pieces of their rig, ready to sit beside Oyen's."""
    src = (PROJ.parent / f"{pet.lower()}_base" / "scene.rml").read_text()

    def block(name: str) -> str:
        return re.search(rf'^    <Artboard [^\n]*name="{pet} {name}".*?^    </Artboard>\n', src, re.S | re.M).group()

    jobs = pool.map(clean, ((block("Turnaround"), "joystick_body", "901"), (block("Head"), "yaw", "902")))
    return lambda: join(pet, src, *jobs)


def join(pet: str, src: str, rig: str, head: str) -> dict[str, str]:
    head = adv.lower_closed_eyes(adv.lids(head))
    if pet == "Tobi":  # lashes ride on the lids
        head = sub1(r'(<LinearAnimation duration="60" name="lids" id="903:1">)', lambda m: m[1] + "".join(
            f'<KeyedObject objectId="907:{i}" id="907:{i}1"><KeyedProperty property="y" id="907:{i}2"><KeyFrameDouble value="0" frame="14" interpolationType="linear" id="907:{i}3"/>'
            f'<KeyFrameDouble value="62" frame="60" interpolationType="linear" id="907:{i}4"/></KeyedProperty></KeyedObject>' for i in (1, 2)), head)
    named = lambda n: re.search(rf'<NestedRemapAnimation [^>]*name="{n}" id="([^"]+)"', rig)[1]
    twin = {JOY_BODY: "200:12", JOY_HEAD: "200:9", SHADOW: "200:4", MOUTH: named("mouth"), NOD: named("nod"), adv.SHUT: named("eyes_shut"), adv.SLEEP: named("eyes_sleep")}
    rig = lid_player(rig, twin[NOD])
    rig = re.sub(r"\s*<DataBindContext [^>]*/>", "", rig)
    component = re.search(rf'^    <ComponentAsset [^\n]*name="{pet} Head"[^\n]*\n', src, re.M).group()
    move = lambda text: re.sub(r"\b(\d+):(\d+)\b", lambda m: f"{int(m[1]) + FRIENDS[pet]}:{m[2]}", text)
    rig, head, component = (move(t) for t in (rig, head, component))
    rig = wire(rig, pet, lambda i: move(twin.get(i, i)), FRIEND_BINDS)
    parts = {"art": "", "controls": "", "timelines": ""}
    for e in ET.fromstring(rig):
        if e.tag != "StateMachine":
            e.tail = "\n"
            parts["timelines" if e.tag == "LinearAnimation" else "controls" if e.tag == "Joystick" or e.get("name") == "turn_handle" else "art"] += ET.tostring(e, encoding="unicode")
    idle = re.search(r'<LinearAnimation [^>]*name="idle" id="([^"]+)"', rig)[1]
    layer_ = (f'<StateMachineLayer name="{pet}_idle" id="{Ids.new()}"><AnimationState animationId="{idle}" x="200" stateName="{pet}_idle" id="{(s := Ids.new())}"/><AnyState y="-100" id="{Ids.new()}"/>'
              f'<EntryState id="{Ids.new()}"><StateTransition stateToId="{s}" id="{Ids.new()}"/></EntryState><ExitState x="400" y="-100" id="{Ids.new()}"/></StateMachineLayer>')
    head = re.sub(r' spaceId="[^"]*"', "", head, count=1)
    return {**parts, "layer": layer_, "head": head, "component": component}


def stand(pet: str) -> str:
    """The start of a pet's own place on the stage: where he is, how far away, and whether he is the one in front."""
    binds = bind(f"atX_{pet}", X) + bind(f"atY_{pet}", Y) + bind(f"size_{pet}", SX) + bind(f"size_{pet}", SY)
    return (f'<Solo activeComponentId="{PETS[pet] if pet == "Oyen" else SHOWN[pet] + "0"}" name="shown_{pet}" id="{SHOWN[pet]}"><Node name="nobody" id="{SHOWN[pet]}0"/>'
            f'<Node x="{adv.CENTRE - adv.RIG_X:.2f}" y="{FEET - adv.RIG_FEET}" name="travel" id="{PETS[pet]}">{binds}<DrawRules drawTargetId="{RULES[pet]}0" name="order" id="{RULES[pet]}">'
            f'<DrawTarget drawableId="{REST[pet]}" name="own_place" id="{RULES[pet]}0"/><DrawTarget drawableId="{LEAD}" name="in_front" id="{RULES[pet]}1"/></DrawRules>\n')


def anchor(name: str, ident: str) -> str:
    """An empty shape: a pet is drawn just above it. The targets have to sit in the pet's own rules, or his limbs lose their order."""
    return f'<Shape name="{name}" id="{ident}">{field.box(0, 0, 1, 1)}</Shape>'


def choose(name: str, number: int, keys: dict[str, tuple[str, str, str]]) -> tuple[str, str]:
    """A joystick that switches things over: 0 the first, 1 the second. keys: object -> property, first, second."""
    anim = f"924:{number}"
    stick = f'<Joystick posX="-900" posY="{900 + 60 * number}" width="100" height="20" xId="{anim}" name="{name}" id="924:{number}0">{bind(name, JOY)}</Joystick>\n'
    rows = "".join(f'<KeyedObject objectId="{o}" id="{Ids.new()}"><KeyedProperty property="{p}" id="{Ids.new()}"><KeyFrameId value="{a}" frame="0" id="{Ids.new()}"/>'
                   f'<KeyFrameId value="{b}" frame="45" id="{Ids.new()}"/></KeyedProperty></KeyedObject>' for o, (p, a, b) in keys.items())
    return stick, f'<LinearAnimation duration="60" name="{name}" id="{anim}">{rows}</LinearAnimation>\n'


def build() -> None:
    src = (RUN_SLIDE / "source" / "oyen_base.xml").read_text()

    def block(tag: str, name: str) -> str:
        return re.search(rf'^    <{tag} [^\n]*name="{name}".*?^    </{tag}>\n', src, re.S | re.M).group()

    head, rig, model = block("Artboard", "Oyen Head"), block("Artboard", "Oyen Turnaround"), block("ViewModel", "OyenTurnaround")
    component = re.search(r'^    <ComponentAsset artboardId="50:137"[^\n]*\n', src, re.M).group()
    with ProcessPoolExecutor() as pool:  # six slow jobs at once
        started = {p: friend(p, pool) for p in FRIENDS}
        rig, head = ("    " + x for x in pool.map(clean, ((rig, "joystick_body", "901"), (head, "yaw", "902"))))
        friends = {p: job() for p, job in started.items()}
    head = sub1(r'<Node name="cheek_fluff"', '<Node scaleX="0" scaleY="0" name="cheek_fluff"', adv.lower_closed_eyes(adv.lids(head)))
    rig = lid_player(rig, NOD)
    rig, n = re.subn(r'\s*<DataBindContext sourcePathIds="50:1628-50:16(?:29|30|31)"[^>]*/>', "", rig)
    assert n == 3

    rig = wire(rig, "Oyen")

    brain = f'<ScriptedDrawable scriptAssetId="{SCRIPT}" name="brain" id="{BRAIN}"><FocusData id="{Ids.new()}"/></ScriptedDrawable>'
    solo = lambda n, name, one, two: (f'<Solo activeComponentId="925:{n}1" name="{name}" id="925:{n}"><Node name="field" id="925:{n}1">{one}</Node><Node name="arena" id="925:{n}2">{two}</Node></Solo>')
    looks = faces()
    over = (arena.curtain(bind) + solo(1, "over", buttons() + layer("front", field.front), arena.screen(bind, say, looks, arrow, rabbit(), turtle()) + layer("verge", arena.verge(bind)))
            + brain + anchor("in_front", LEAD))
    ground = arena.photo_views(bind, list(looks.values())) + arena.glow(bind) + arena.spots(bind) + arena.line(bind, "startX", "START", GREEN) + arena.line(bind, "finishX", "FINISH", RED)
    far = [f for f in looks.values()]
    under = ("".join(anchor(f"place_{p}", i) for p, i in REST.items()) + solo(2, "under", layer("middle", field.middle) + layer("back", field.back),
                                         ground + layer("track", arena.track(bind)) + layer("crowd", arena.crowd(bind, far)) + layer("tents", arena.tents(bind)) + arena.blimp())
             + layer("ridge", field.ridge) + field.birds() + field.drifting_clouds() + field.sky())
    rig = sub1(r'width="437\.17999" height="594\.78003" x="620" name="Oyen Turnaround"', f'width="{W}" height="{H}" x="620" name="Oyen Play"', rig)
    rig = sub1(r'(        <Node x="218\.59" y="518" name="lean" id="413:1">)', lambda m: f'{over}\n{stand("Oyen")}{m[1]}', rig)
    end = "\n</Node></Solo>\n"
    rig = sub1(r'(\n        <Joystick [^\n]*name="Head" id="50:1645")', lambda m: end + "".join(stand(p) + f["art"] + end for p, f in friends.items()) + f"{under}{m[1]}", rig)
    chosen = [choose("place", 1, {f"925:{n}": ("activeComponentId", f"925:{n}1", f"925:{n}2") for n in (1, 2)})]
    for i, p in enumerate(PETS):
        chosen += [choose(f"shown_{p}", 2 + i, {SHOWN[p]: ("activeComponentId", SHOWN[p] + "0", PETS[p])}), choose(f"lead_{p}", 5 + i, {RULES[p]: ("drawTargetId", RULES[p] + "0", RULES[p] + "1")})]
    rig, rims, switches = rim.add_rims(rig, {"Oyen": head, **{p: f["head"] for p, f in friends.items()}}, PETS, bind)
    chosen += [choose(f"rimOn_{p}", 11 + i, {solo: ("activeComponentId", off, on)}) for i, (p, (solo, off, on)) in enumerate(switches.items())]
    sticks = "".join(c[0] for c in chosen) + "".join(f["controls"] for f in friends.values())
    rig = sub1(r'(\n        <LinearAnimation [^\n]*name="try_joysticks")', lambda m: "\n" + sticks + m[1], rig)
    more = "".join(c[1] for c in chosen) + "".join(f["timelines"] for f in friends.values())
    rig = sub1(r'(        <StateMachine name="Oyen Turnaround" id="50:1639">)', lambda m: more + timeline("900:2").replace('name="run_slide"', 'name="field_life"') + "\n" + m[1], rig)
    state = (f'<StateMachineLayer name="field_life" id="900:3"><AnimationState animationId="900:2" x="200" stateName="field_life" id="900:4">'
             f'<FocusActionTarget targetId="{BRAIN}" id="{Ids.new()}"/></AnimationState>'
             '<AnyState y="-100" id="900:5"/><EntryState id="900:6"><StateTransition stateToId="900:4" id="900:7"/></EntryState>'
             '<ExitState x="400" y="-100" id="900:8"/></StateMachineLayer>')
    rig = sub1(r'(\n        </StateMachine>)', lambda m: "\n" + state + "".join(f["layer"] for f in friends.values()) + m[1], rig)

    model = sub1(r'(\n        <ViewModelInstance )', lambda m: "".join(f'\n        <ViewModelPropertyString name="{p}" id="{i}"/>' for p, i in words.items()) + "".join(f'\n        <ViewModelPropertyNumber name="{p}" id="{i}"/>' for p, i in props.items()) + m[1], model)
    model = sub1(r'(\n        </ViewModelInstance>)', lambda m: "".join(
        f'\n            <ViewModelInstanceNumber propertyValue="{START.get(p, START.get(p.rsplit("_", 1)[0], 0)):.6g}" viewModelPropertyId="{i}" id="922:{k}"/>'
        for k, (p, i) in enumerate(props.items(), 1)) + "".join(
        f'\n            <ViewModelInstanceString propertyValue="" viewModelPropertyId="{i}" id="927:{k}"/>' for k, i in enumerate(words.values(), 1)) + m[1], model)
    assert not [k for k in tracks if k[1] == "opacity"]
    rig, head = (t.replace(' spaceId="2:1"', "", 1) for t in (rig, head))
    font = f'    <FontAsset file="Nunito-Black.ttf" name="Nunito Black" id="{arena.FONT}"/>\n'
    font += "".join(f'    <AudioAsset file="sounds/{n}.flac" name="{n}" id="931:{i}"/>\n' for i, n in enumerate(sounds.NAMES, 1))
    script = font + f'    <ScriptAsset file="oyen.luau" name="oyen" id="{SCRIPT}"/>\n'
    rig, n = re.subn(r'colorValue="1A3D3D6B"', 'colorValue="403D3D6B"', rig)  # the shadows: dark enough to see them change size
    assert n == 3, n
    (PROJ / "scene.rml").write_text(src[:src.index("\n") + 1] + rig + head + component + "".join(f["head"] + f["component"] for f in friends.values()) + rims + script + model + "</Rive>\n")
    print(f"scene.rml written: {len(props)} values driven by oyen.luau")


if __name__ == "__main__":
    build()
