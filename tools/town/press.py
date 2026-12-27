"""press.py   work/pictures/*.png -> game/assets/town/pictures/*.bc7: the same pictures, packed for the graphics card. pack.py and bring.py call it; what has not changed is left alone.
One file is one layer, with all its smaller sizes (its width, the length of the data, the data packed once more with zstd; Godot's own .res would count as a model in tools/materials.py): kit_0 ... kit_8, far for the houses far away, one for each shared surface, sheet_0 ... for the own pictures of the sets. Each as _base and _relief.
The card keeps them packed: a quarter of the memory, and the start does not have to unpack PNG or to work out the smaller sizes.
The packing stores alpha apart from the colors. So the relief has x of its normal there, y in green, and in red and blue the third value (kit and far: height, surfaces and sheets: shine). Side by side in one color they would spoil each other."""

import hashlib
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from play import engine  # noqa: E402

FROM = Path(__file__).resolve().parent / "work" / "pictures"
SETS = ROOT / "game" / "assets" / "town" / "sets" / "list.json"
OUT = ROOT / "game" / "assets" / "town" / "pictures"
WIDE = 2048
WAY = 2  # raise it when the layout of the files changes


def layers():
    """name of a layer -> its picture"""
    known = json.loads(SETS.read_text())
    for kind in ("base", "relief"):
        get = lambda n: np.asarray(Image.open(FROM / f"{n}_{kind}.png").convert("RGBA"))
        kit = get("kit")
        w = kit.shape[1]
        for i in range(kit.shape[0] // w):
            yield f"kit_{i}_{kind}", kit[i * w : (i + 1) * w], 2
        yield f"far_{kind}", get("far"), 2
        for n in known["shared"]:
            yield f"{n}_{kind}", get(n), 3
        for sheet in sorted({q[4] for q in known["own"].values()}):
            all_ = np.zeros((WIDE, WIDE, 4), np.uint8)
            for n, (x, y, w, h, s) in known["own"].items():
                if s == sheet:
                    all_[y : y + h, x : x + w] = get(n)
            yield f"sheet_{sheet}_{kind}", all_, 3


def press():
    OUT.mkdir(parents=True, exist_ok=True)
    note = OUT / "made_from.json"
    was = json.loads(note.read_text()) if note.exists() else {}
    now, jobs = {}, []
    for name, a, third in layers():
        if name.endswith("_relief"):
            a = np.dstack([a[..., third], a[..., 1], a[..., third], a[..., 0]])
        a = np.ascontiguousarray(a)
        now[name] = hashlib.sha256(bytes([WAY]) + a.tobytes()).hexdigest()[:20]
        if was.get(name) != now[name] or not (OUT / f"{name}.bc7").exists():
            raw = FROM / f"{name}.raw"
            raw.write_bytes(a.tobytes())
            jobs.append((name, raw, a.shape[0]))
    if jobs:
        list_ = FROM / "list.txt"
        list_.write_text("\n".join(f"{raw}\t{w}\t{OUT / f'new_{n}.bc7'}" for n, raw, w in jobs), encoding="utf-8")
        subprocess.run(
            [engine(), "--headless", "--script", Path(__file__).with_suffix(".gd"), "--", list_], check=True, stdout=subprocess.DEVNULL
        )
        missing = [n for n, *_ in jobs if not (OUT / f"new_{n}.bc7").exists()]
        assert not missing, f"not packed: {missing}"
        for n, raw, _ in jobs:
            (OUT / f"new_{n}.bc7").replace(OUT / f"{n}.bc7")
            raw.unlink()
    for old in OUT.glob("*.bc7"):
        if old.stem not in now:
            old.unlink()
    note.write_text(json.dumps(now, indent=1, sort_keys=True), newline="\n")
    print(
        f"pictures: {len(jobs)} packed, {len(now) - len(jobs)} as before, {sum(f.stat().st_size for f in OUT.glob('*.bc7')) / 1e6:.0f} MB"
    )


if __name__ == "__main__":
    press()
