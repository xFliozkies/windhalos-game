"""Where the scripts write. What both lands share (stone, noise, clouds, grass, heather, juniper) lies in game/data/, what belongs to one land in game/data/NAME/.
play.py names the land in LAND and puts this folder in PYTHONPATH, so that the scripts of land/red/ find what they share."""

import os
from pathlib import Path

GAME = Path(__file__).resolve().parent.parent / "game"
SHARED = GAME / "data"
OUT = SHARED / os.environ.get("LAND", "highland")
