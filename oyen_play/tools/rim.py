"""The white rim round a pet: a second, pruned copy of his rig that lies behind him, drawn with thick white lines only.

The copy keeps every joint, key and binding of the parts that make his outline, so it moves exactly as he does.
"""
from __future__ import annotations

import copy
import re
import xml.etree.ElementTree as ET
from collections.abc import Callable

from rig import Ids

BODY = re.compile(r"(torso_base|overalls_base|bandana_light|collar_band|collar_[RL]_lobe_\d|tail_shape|tail_stroke|leg_[RL]_(base|thigh))$")
ARM = re.compile(r"(arm_[RL]_(upper|forearm)|hand_[RL]_(palm|thumb|finger_(index|middle|little)))$")
HEAD = re.compile(r"(head_base|ear_[RL]_outer|cheek_tuft_[RL]_spike_\d)$")
PATHS = ("PointsPath", "Ellipse", "Rectangle")
WIDE = 30  # how thick the line is; half of it shows. Repeated in oyen.luau
THIN, THIN_COLOUR = 9, "FFDDB98A"  # Oyen is white himself: a fine line keeps him apart from his rim
ID = re.compile(r"\b\d+:\d+\b")


def wanted(shape: ET.Element, way: tuple[str, ...]) -> bool:
    name = shape.get("name", "")
    if ARM.match(name):  # his arms are there twice, before and behind him; from the front one is enough
        return any("front_swing" in w for w in way)
    return bool(HEAD.match(name) or BODY.match(name)) and "tail_swing_front" not in way


def line(shape: ET.Element, bind: Callable[[str], str] | None) -> str:
    own = shape.find("Stroke")
    old = own is not None and shape.find("Fill") is None  # a part that is itself a line: the rim has to be wider than that
    more = float(own.get("thickness", 1)) if old else 0
    if bind is None:
        return (f'<Stroke thickness="{THIN + more:g}" cap="round" join="round" name="thin" id="{Ids.new()}"><SolidColor colorValue="{THIN_COLOUR}" id="{Ids.new()}"/></Stroke>')
    return (f'<Stroke thickness="{WIDE + more:g}" cap="round" join="round" name="rim" id="{Ids.new()}">'
            f'<SolidColor colorValue="FFFFFFFF" id="{Ids.new()}"/>{bind("rimTail" if old else "rim")}</Stroke>')


def prune(e: ET.Element, way: tuple[str, ...], bind: Callable[[str], str] | None) -> ET.Element | None:
    if e.tag == "Shape":
        if not wanted(e, way):
            return None
        out = ET.Element("Shape", e.attrib)
        out.extend(copy.deepcopy(c) for c in e if c.tag in PATHS or c.tag == "DataBindContext")
        out.append(ET.fromstring(line(e, bind)))
    else:
        out = ET.Element(e.tag, e.attrib)
        kept = [k for c in e if c.tag in ("Node", "Shape", "Solo") and (k := prune(c, (*way, e.get("name", "")), bind)) is not None]
        nested = [copy.deepcopy(c) for c in e if c.tag == "NestedArtboard"]
        if not kept and not nested:
            return None
        out.extend(copy.deepcopy(c) for c in e if c.tag == "DataBindContext")
        out.extend(kept + nested)
    if ARM.match(e.get("name", "")) is None and re.match(r"arm_[RL]_front$", e.get("name", "")):
        out.attrib.pop("opacity", None)
    return out


def rename(text: str, ids: dict[str, str]) -> str:
    return ID.sub(lambda m: ids.get(m[0], m[0]), text)


def declared(e: ET.Element) -> dict[str, str]:
    return {x.get("id"): Ids.new() for x in e.iter() if x.get("id")}


def head_rim(head: str, pet: str, thin: bool) -> tuple[str, dict[str, str]]:
    """The same head with nothing left but its outline, and which id became which."""
    art = ET.fromstring(head)
    art.attrib.pop("spaceId", None)
    drawn = [c for c in art if c.tag in ("Node", "Shape", "Solo")]
    for c in drawn:
        art.remove(c)
    kept = [k for c in drawn if (k := prune(c, (), None if thin else lambda _: "")) is not None]
    here = {x.get("id") for k in kept for x in k.iter()}
    for t in art.iter("LinearAnimation"):
        for o in [o for o in t if o.tag == "KeyedObject" and o.get("objectId") not in here]:
            t.remove(o)
    lines = [] if thin else [x.get("id") for k in kept for x in k.iter("Stroke")]
    grow = ET.fromstring(f'<LinearAnimation duration="60" name="rim" id="{Ids.new()}">' + "".join(
        f'<KeyedObject objectId="{i}" id="{Ids.new()}"><KeyedProperty property="thickness" id="{Ids.new()}"><KeyFrameDouble value="0" frame="0" interpolationType="linear" id="{Ids.new()}"/>'
        f'<KeyFrameDouble value="{WIDE}" frame="60" interpolationType="linear" id="{Ids.new()}"/></KeyedProperty></KeyedObject>' for i in lines) + "</LinearAnimation>")
    first = next(i for i, c in enumerate(art) if c.tag == "LinearAnimation")
    art.insert(first, grow)
    for k in reversed(kept):
        art.insert(first, k)
    ids = declared(art)
    ids["rim"] = ids[grow.get("id")]
    what = "Line" if thin else "Rim"
    art.set("name", f"{pet} Head {what}")
    art.set("y", "1700" if thin else "900")
    out = rename(ET.tostring(art, encoding="unicode"), ids)
    return out + f'<ComponentAsset artboardId="{ids[ET.fromstring(head).get("id")]}" name="{pet} Head {what}" id="{Ids.new()}"/>\n', ids


def add_rims(rig: str, heads: dict[str, str], pets: dict[str, str], bind: Callable[[str, int], str]) -> tuple[str, str, dict[str, str]]:
    """Puts a rim behind every pet. Returns the stage, the extra heads, and the switch (a Solo) that shows each rim."""
    space = re.match(r"\s*", rig)[0]
    stage = ET.fromstring(rig)
    extra, switches = "", {}
    twins: list[dict[str, str]] = []
    for pet, travel in pets.items():
        place = next(n for n in stage.iter("Node") if n.get("id") == travel)
        body = next(c for c in place if c.get("name") == "lean")
        text = ""
        for thin in (True, False) if pet == "Oyen" else (False,):
            copy_ = prune(body, (), None if thin else lambda what: bind(f"{what}_{pet}", 47))
            assert copy_ is not None
            art, heads_ids = head_rim(heads[pet], pet, thin)
            extra += art
            ids = declared(copy_)
            text += rename(ET.tostring(copy_, encoding="unicode"), {**heads_ids, **ids}).replace(
                "</NestedArtboard>", "</NestedArtboard>" if thin else f'<NestedRemapAnimation time="0" animationId="{heads_ids["rim"]}" name="rim" id="{Ids.new()}">{bind(f"rimOn_{pet}", 202)}</NestedRemapAnimation></NestedArtboard>')
            twins.append(ids)
        solo, nobody, shown = Ids.new(), Ids.new(), Ids.new()
        switches[pet] = (solo, nobody, shown)
        place.insert(list(place).index(body) + 1, ET.fromstring(f'<Solo activeComponentId="{nobody}" name="rim_{pet}" id="{solo}"><Node name="none" id="{nobody}"/><Node name="rim" id="{shown}">{text}</Node></Solo>'))
    arms = {i for n in stage.iter("Node") if re.match(r"arm_[RL]_front$", n.get("name", "")) for i in [n.get("id")]}
    for t in stage.iter("LinearAnimation"):
        for o, ids in [(o, ids) for o in t if o.tag == "KeyedObject" for ids in twins if o.get("objectId") in ids]:
            twin = copy.deepcopy(o)
            if o.get("objectId") in arms:
                for p in [p for p in twin if p.get("property") == "opacity"]:
                    twin.remove(p)
            if len(twin):
                for x in twin.iter():
                    if x.get("id"):
                        x.set("id", Ids.new())
                twin.set("objectId", ids[o.get("objectId")])
                t.append(twin)
    return space + ET.tostring(stage, encoding="unicode") + "\n", extra, switches
