"""Films of hands at work, with the game's own sound, picture by picture out of the game however slow the computer is:
uv run --with imageio-ffmpeg python tools/craft/film.py OUT SHOTS [WIDTHxHEIGHT]   SHOTS: chop,stone_axe,cord_coil,pick,pull,tak,ren,take,taki,taku,gar,rin_rag,tak_mor,rag_mulu,mul (what a friend sees; the last four also with _side), own_axe,own_chop, dragon, dragon_eyes (what the rider sees)
Each becomes OUT/NAME.mp4. The game says in its log which pictures belong to it (films() in game/hom/test.gd, film() in game/dragon/test.gd)."""

import os
import re
import subprocess
import sys
import time
from pathlib import Path

import imageio_ffmpeg

ROOT = Path(__file__).resolve().parents[2]
HOME = ROOT.parents[1] if ROOT.parent.name == "worlds" else ROOT
FF = imageio_ffmpeg.get_ffmpeg_exe()


def main():
    out, shots = Path(sys.argv[1]).resolve(), sys.argv[2]
    w, h = (sys.argv[3] if len(sys.argv) > 3 else "1280x720").split("x")
    out.mkdir(parents=True, exist_ok=True)
    raw, log = out / f"raw-{shots.replace(',', '-')}.avi", out / f"raw-{shots.replace(',', '-')}.log"
    settings = ROOT / "game/override.cfg"
    if settings.exists():
        sys.exit("game/override.cfg exists already: somebody else is filming, or it was left there")
    settings.write_text(
        f"[display]\nwindow/size/viewport_width={w}\nwindow/size/viewport_height={h}\nwindow/size/window_width_override={w}\n"
        f'window/size/window_height_override={h}\nwindow/stretch/mode="viewport"\n[editor]\nmovie_writer/video_quality=0.95\n'
    )
    engine = next((HOME / ".local/godot-4.8").glob("Godot*x86_64"))
    what = (
        ["--tour", out, "--ride", "film" if shots == "dragon" else "eyes"]
        if shots in ("dragon", "dragon_eyes")
        else ["--hom", out, "--part", "film", "--shots", shots]
    )
    try:
        with open(log, "w") as f:
            game = subprocess.Popen(
                [engine, "--path", ROOT / "game", "--write-movie", raw, "--fixed-fps", "60", "--", *what],
                stdout=f,
                stderr=subprocess.STDOUT,
            )
            end = time.time() + float(os.environ.get("MOST", "560"))
            while game.poll() is None:
                time.sleep(0.5)
                if time.time() > end or "SCRIPT ERROR" in log.read_text(errors="replace"):
                    print("stopped: too slow, or a script is wrong")
                    game.kill()
                    game.wait()
    finally:
        settings.unlink()
    said = log.read_text(errors="replace")
    print("\n".join(x for x in said.splitlines() if re.match("FILM|HOM|SCRIPT|ERROR|   at", x))[:3000])
    for name, a, b in re.findall(r"FILM (\w+) (\d+) (\d+)", said):
        a, b = int(a), int(b)
        subprocess.run(
            [FF, "-v", "error", "-y", "-ss", f"{a / 60:.4f}", "-i", raw, "-t", f"{(b - a) / 60:.4f}", "-c:v", "libx264", "-crf", "17"]
            + ["-preset", "medium", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", out / f"{name}.mp4"],
            check=True,
        )
        print(name, f"{(b - a) / 60:.1f} s")
    raw.unlink(missing_ok=True)


main()
