"""Everything people made is made of something, and that comes from somewhere. This script holds the project to it; game/materials/README.md explains the rule.

uv run play.py materials                 check everything, then say what is still missing in the world
uv run play.py materials FILE.json ...   check the pieces of a set that is not in the game yet (the workshop's final/pieces.json)

It stops with an error if
- a file in game/assets, or a model anywhere in game/, is not listed in game/materials/assets.json
- something made has no made_of, or names a material that materials.json does not know, or an amount that is not above 0
- a material cannot be reached with bare hands from what grows and lies in the land, step by step, tools and places included
Only Python itself is needed: it runs in the hook before every commit and on GitHub."""

import json, sys
from fnmatch import fnmatch
from pathlib import Path

GAME = Path(__file__).resolve().parent.parent / "game"
MODELS = {".glb", ".gltf", ".obj", ".fbx", ".blend", ".bin", ".res", ".mesh"}
KINDS = {
    "made": "made by people: needs made_of, or pieces",
    "nature": "grows or lies in the land by itself",
    "wonder": "of the God or its shards: nobody can make it",
    "body": "a living body",
    "plan": "where things stand",
    "picture": "a picture, a font",
    "text": "words for us",
}
SKIP = {"data", "addons", ".godot"}  # built or downloaded, not in Git


def once(pairs: list) -> dict:
    """JSON keeps the last of two equal names without a word. Here that is a fault: somebody's entry would vanish in a merge."""
    out = {}
    for name, value in pairs:
        if name in out:
            raise ValueError(f'"{name}" stands there twice')
        out[name] = value
    return out


def read(path: Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=once)
    except (OSError, ValueError) as fault:
        sys.exit(f"materials: {path}: {fault}")


def amounts(where: str, made_of, known: dict, faults: list) -> None:
    if not isinstance(made_of, dict) or not made_of:
        faults.append(f'{where}: made_of is missing. Say what it is made of, for example "made_of": {{"oak board": 4, "oak peg": 6}}')
        return
    for name, amount in made_of.items():
        if name not in known:
            say = next((k for k, v in known.items() if name in v.get("also", [])), "")
            faults.append(
                f'{where}: unknown material "{name}". '
                + (f'Say "{say}"' if say else "Take one from materials.json, or add it there with its source")
            )
        if isinstance(amount, bool) or not isinstance(amount, (int, float)) or not amount > 0:
            faults.append(f'{where}: {amount!r} of "{name}" is not an amount above 0')


def pieces(path: Path) -> dict:
    """The pieces of a set: a list with names, or {"pieces": {name: ...}}."""
    found = read(path)
    if isinstance(found, dict):
        found = found.get("pieces", found)
    if isinstance(found, list):
        return {p.get("name", f"number {i}"): p for i, p in enumerate(found)}
    return found


def check_list(book: dict, faults: list) -> None:
    """Is every material explained, and can it be reached?"""
    nature, known, tools, places = (book.get(k, {}) for k in ("nature", "materials", "tools", "places"))
    jobs = {job for t in tools.values() for job in t.get("does", [])} | {"hand"}
    for name, n in nature.items():
        if not n.get("where"):
            faults.append(f'nature, "{name}": where is it found?')
    for name, m in known.items():
        where = f'material "{name}"'
        if not m.get("unit"):
            faults.append(f"{where}: unit is missing. How much is one of it?")
        if ("take" in m) == ("made_of" in m):
            faults.append(f"{where}: needs either take (from nature) or made_of")
        elif "take" in m and m["take"] not in nature:
            faults.append(f'{where}: "{m["take"]}" does not stand under nature')
        elif "made_of" in m:
            amounts(where, m["made_of"], known, faults)
            if not m.get("gives", 0) > 0:
                faults.append(f"{where}: gives is missing. How many come out?")
        if m.get("by") not in jobs:
            faults.append(f'{where}: no tool does "{m.get("by")}"')
        if "at" in m and m["at"] not in places:
            faults.append(f'{where}: the place "{m["at"]}" is unknown')
    for kind, things in (("tool", tools), ("place", places)):
        for name, t in things.items():
            amounts(f'{kind} "{name}"', t.get("made_of"), known, faults)
    if faults:
        return
    # with bare hands to the end: take what can be taken, make what can be made, until nothing new comes
    have, can, stand, before = set(), {"hand"}, set(), -1
    while before != len(have) + len(can) + len(stand):
        before = len(have) + len(can) + len(stand)
        have |= {n for n, m in known.items() if m["by"] in can and m.get("at") in stand | {None} and have.issuperset(m.get("made_of", {}))}
        can |= {job for t in tools.values() if have.issuperset(t["made_of"]) for job in t["does"]}
        stand |= {n for n, p in places.items() if have.issuperset(p["made_of"])}
    for name in known:
        if name not in have:
            m = known[name]
            lack = (
                [x for x in m.get("made_of", {}) if x not in have]
                + [x for x in (m["by"],) if x not in can]
                + [x for x in (m.get("at"),) if x and x not in stand]
            )
            faults.append(f'material "{name}": nobody can ever get it. Out of reach before it: {", ".join(lack)}')


def check_game(known: dict, faults: list) -> dict:
    """Is every file listed, and does everything made say what it is made of? Returns the made things."""
    rows = read(GAME / "materials/assets.json")
    used, made = set(), {}
    for path in sorted(GAME.rglob("*")):
        name = path.relative_to(GAME).as_posix()
        if not path.is_file() or name.split("/")[0] in SKIP or path.suffix in (".import", ".uid") or path.name == ".gdignore":
            continue
        model = path.suffix.lower() in MODELS
        if not model and not name.startswith("assets/"):
            continue
        row = next((i for i, r in enumerate(rows) if fnmatch(name, r["files"])), None)
        if row is None:
            faults.append(f"game/{name}: not listed in game/materials/assets.json. Is it made by people, or nature?")
            continue
        used.add(row)
        if model and rows[row]["kind"] in ("picture", "text", "plan"):
            faults.append(f"game/{name}: this is a model, not a {rows[row]['kind']}")
    for i, r in enumerate(rows):
        where = f'assets.json, "{r["files"]}"'
        if r.get("kind") not in KINDS:
            faults.append(f"{where}: kind must be one of {', '.join(KINDS)}")
        elif i not in used:
            faults.append(f"{where}: there is no such file any more")
        elif r["kind"] == "made" and "pieces" in r:
            for name, piece in pieces(GAME / r["pieces"]).items():
                amounts(f'{r["pieces"]}, "{name}"', piece.get("made_of"), known, faults)
                made[name] = piece
        elif r["kind"] == "made":
            amounts(where, r.get("made_of"), known, faults)
            made[r["files"]] = r
    return made


def main(files: list[str]) -> None:
    book, faults = read(GAME / "materials/materials.json"), []
    known = book.get("materials", {})
    check_list(book, faults)
    made = {}
    if files:
        for f in files:
            for name, piece in pieces(Path(f)).items():
                amounts(f'{f}, "{name}"', piece.get("made_of"), known, faults)
                made[name] = piece
    else:
        made = check_game(known, faults)
    if faults:
        print("\n".join(faults))
        sys.exit(f"materials: {len(faults)} faults. The rule: game/materials/README.md")
    print(
        f"materials: {len(made)} made things, {len(known)} materials, all of them can be reached from {len(book['nature'])} things in nature. No faults."
    )
    if not files:
        for part, title in (
            ("nature", "Still without a model in the land"),
            ("tools", "Tools still without a model"),
            ("places", "Places still without a model"),
        ):
            print(f"{title}: " + ", ".join(n for n, x in book[part].items() if x.get("asset") == "missing"))


if __name__ == "__main__":
    main(sys.argv[1:])
