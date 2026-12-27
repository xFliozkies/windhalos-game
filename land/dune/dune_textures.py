"""Only once, by hand: turns the four materials of the project owner (2048 x 2048 PNG) into what the game loads, game/assets/dune/. play.py does not call it; its results are in Git.
uv run --with numpy --with pillow python land/dune/dune_textures.py FOLDER_WITH_Dune_Ripple_Wash_Sandstone

NAME_base.webp: color, alpha its height. NAME_normal.webp: red and green the relief (green up), blue how open the place lies.
Roughness and metal are left out: the light of this world has no gloss and asks for neither."""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "dune"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for folder in sorted(Path(sys.argv[1]).iterdir()):
        if folder.name not in ("Dune", "Ripple", "Wash", "Sandstone"):
            continue
        find = lambda what: Image.open(next(folder.glob(f"*{what}.png")))  # noqa: E731
        name = folder.name.lower()
        color = np.asarray(find("BaseColor").convert("RGB"))
        high = np.asarray(find("Height")).astype(np.float32)
        lo, hi = np.percentile(high, [0.05, 99.95])
        high = np.clip((high - lo) / (hi - lo) * 255 + 0.5, 0, 255).astype(np.uint8)
        relief = np.array(find("NormalGL").convert("RGB"))
        relief[..., 2] = np.asarray(find("ORM").convert("RGB"))[..., 0]
        Image.fromarray(np.dstack([color, high])).save(OUT / f"{name}_base.webp", quality=90, alpha_quality=60, method=6)
        Image.fromarray(relief).save(OUT / f"{name}_normal.webp", quality=93, method=6)
    for f in sorted(OUT.iterdir()):
        print(f.name, "%.2f MB" % (f.stat().st_size / 1e6))


if __name__ == "__main__":
    main()
