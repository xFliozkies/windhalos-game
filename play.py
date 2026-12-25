# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy==2.5.5", "scipy==1.18.1", "pillow==13.0.0", "ziglang==0.17.1"]
# ///
"""Windhalos: sets up whatever is missing, then starts the game. The same on Linux and Windows.

uv run play.py              play. The first time it downloads the engine and builds the land
uv run play.py setup        only set up
uv run play.py land         build the land again
uv run play.py check        200 walkers cross the land without a picture; must report 0 stops without a reason and 0 falls through the land
uv run play.py friends      a host and 5 guests play together without a picture (--code 1: over the internet, by invite code)
uv run play.py package      builds/Windhalos-Windows.zip: the finished game for friends. Unzip, double-click Windhalos.exe
uv run play.py --pics DIR   anything that begins with -- goes to the game (see game/main.gd)
"""

import hashlib, os, platform, shutil, subprocess, sys, time, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent
GAME, LAND, LOCAL = ROOT / "game", ROOT / "land", ROOT / ".local"
WINDOWS = platform.system() == "Windows"
VERSION = "4.8"
URL = f"https://github.com/godotengine/godot/releases/download/{VERSION}-stable/"
ENGINES = {  # system: archive, program, SHA-512 of the archive from Godot's own SHA512-SUMS.txt
    "Linux": (
        f"Godot_v{VERSION}-stable_linux.x86_64.zip",
        f"Godot_v{VERSION}-stable_linux.x86_64",
        "3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b",
    ),
    "Windows": (
        f"Godot_v{VERSION}-stable_win64.exe.zip",
        f"Godot_v{VERSION}-stable_win64.exe",
        "77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a",
    ),
}


def engine(system: str = platform.system()) -> Path:
    """The path of the engine; downloads it once into .local/."""
    if system not in ENGINES or platform.machine().lower() not in ("x86_64", "amd64"):
        sys.exit("Windhalos runs on 64-bit Linux and Windows computers with an Intel or AMD processor.")
    archive, program, checksum = ENGINES[system]
    folder = LOCAL / f"godot-{VERSION}"
    path = folder / program
    if path.exists():
        return path
    folder.mkdir(parents=True, exist_ok=True)
    print(f"Downloading the engine, Godot {VERSION} (about 70 MB) ...", flush=True)
    part = folder / (archive + ".part")
    with urllib.request.urlopen(URL + archive) as source, open(part, "wb") as target:
        shutil.copyfileobj(source, target)
    if hashlib.sha512(part.read_bytes()).hexdigest() != checksum:
        part.unlink()
        sys.exit("The download of the engine is damaged. Please start again.")
    with zipfile.ZipFile(part) as z:
        z.extractall(folder)
    part.unlink()
    path.chmod(0o755)
    return path


# What Godot needs to connect players over the internet (WebRTC), and its SHA-256
LINK = (
    "https://github.com/godotengine/webrtc-native/releases/download/1.2.2-stable/godot-extension-webrtc_native.zip",
    "98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5",
)


def link() -> None:
    """Downloads the WebRTC extension once into game/addons/. Without it the game runs too, only without invite codes."""
    folder = GAME / "addons" / "webrtc_native"
    if (folder / "webrtc_native.gdextension").exists():
        return
    print("Downloading the part for playing together over the internet (about 35 MB) ...", flush=True)
    LOCAL.mkdir(exist_ok=True)
    part = LOCAL / "webrtc.zip.part"
    try:
        with urllib.request.urlopen(LINK[0]) as source, open(part, "wb") as target:
            shutil.copyfileobj(source, target)
        if hashlib.sha256(part.read_bytes()).hexdigest() != LINK[1]:
            raise OSError("the file is damaged")
        with zipfile.ZipFile(part) as z:  # only what runs here; the description last, it says that all is there
            names = [
                n
                for n in z.namelist()
                if n.startswith("addons/webrtc_native/LICENSE") or ".x86_64." in n and (".linux." in n or ".windows." in n)
            ]
            z.extractall(GAME, names)
            z.extract("addons/webrtc_native/webrtc_native.gdextension", GAME)
    except OSError as e:
        print(f"That did not work ({e}). The game starts without invite codes and tries again next time.", flush=True)
    part.unlink(missing_ok=True)


def fingerprint() -> str:
    """Changes when a script that builds the land changes, so the land is built again after a git pull."""
    h = hashlib.sha256()
    for f in sorted([*LAND.glob("*.py"), *LAND.glob("*.c"), GAME / "build.gd"]):
        h.update(f.name.encode() + f.read_bytes().replace(b"\r\n", b"\n"))
    return h.hexdigest()


def make(job: str) -> None:
    """Runs one script of land/, for example "ground fine"."""
    name, *args = job.split()
    r = subprocess.run(
        [sys.executable, "-B", str(LAND / f"{name}.py"), *args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        env={**os.environ, "PYTHONUTF8": "1"},
    )
    if r.returncode:
        raise RuntimeError(f"land/{job}\n{r.stdout}{r.stderr}")


def build_land() -> None:
    try:
        import numpy, PIL, scipy, ziglang  # noqa: F401
    except ImportError:
        sys.exit("Please start with: uv run play.py")
    data = GAME / "data"
    data.mkdir(exist_ok=True)
    for old in data.iterdir():  # remove, never write over: another copy of the game may share these files
        old.unlink()
    (data / ".gdignore").touch()
    began = time.time()
    print("Building the land. This takes a few minutes, only this once ...", flush=True)
    make("compiled")  # first, so that no two scripts compile at the same time
    steps = [["textures", "heather", "juniper", "ground fine", "ground far"], ["cliffs", "mesh", "places"], ["crown"]]
    for n, step in enumerate(steps, 1):
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(make, step))
        print(f"  step {n} of {len(steps) + 1} done", flush=True)
    r = subprocess.run(
        [engine(), "--headless", "--path", GAME, "--script", "res://build.gd"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if not (data / "ground.res").exists():
        sys.exit("The engine could not build the land:\n" + r.stdout + r.stderr)
    (data / "ground.bin").unlink(missing_ok=True)  # 400 MB that only build.gd needed
    (data / "stamp.txt").write_text(fingerprint())
    print(f"The land is ready, {time.time() - began:.0f} seconds.", flush=True)


def setup() -> None:
    engine()
    link()
    stamp = GAME / "data" / "stamp.txt"
    if not stamp.exists() or stamp.read_text() != fingerprint():
        build_land()


def run(args: list[str], engine_args: list[str], game: Path) -> None:
    env = dict(os.environ)
    if not WINDOWS:
        # On a laptop with two graphics chips Linux gives a program the weak one, so the NVIDIA card has to be asked for.
        # Everywhere else, and on Windows, the engine takes the strongest one by itself. CARD=intel: the chip in the processor, for tests
        nvidia = "/usr/share/vulkan/icd.d/nvidia_icd.json"
        if env.get("CARD") == "intel":
            env["VK_DRIVER_FILES"] = "/usr/share/vulkan/icd.d/intel_icd.json"
        elif os.path.exists(nvidia) and os.path.exists("/dev/nvidia0"):
            env.update(__NV_PRIME_RENDER_OFFLOAD="1", __GLX_VENDOR_LIBRARY_NAME="nvidia", VK_DRIVER_FILES=nvidia)
    command = [str(engine()), "--path", ".", *engine_args, "--", *args]
    if WINDOWS:
        sys.exit(subprocess.run(command, cwd=game, env=env).returncode)
    os.chdir(game)
    sys.stdout.flush()
    os.execve(command[0], command, env)


def package() -> None:
    """The finished game for Windows in one zip. Nothing has to be installed: the engine, started in a folder with a project.godot, plays that project."""
    setup()
    out = ROOT / "builds" / "Windhalos-Windows.zip"
    out.parent.mkdir(exist_ok=True)
    part = out.with_suffix(".part")
    print("Packing the game for Windows ...", flush=True)
    top = "Windhalos/"
    with zipfile.ZipFile(part, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as z:
        z.write(engine("Windows"), top + "Windhalos.exe")
        z.writestr(top + "override.cfg", "[display]\nwindow/size/mode=3\n")  # fills the screen, like --fullscreen
        z.writestr(top + "READ ME FIRST.txt", READ_ME.replace("\n", "\r\n"))
        for f in sorted(GAME.rglob("*")):
            name = f.relative_to(GAME).as_posix()
            if (
                f.is_dir()
                or name.startswith(".godot/")
                or name == "launch"
                or f.suffix in (".npz", ".uid")
                or f.name in ("ground.bin", "stamp.txt")
                or ".linux." in name
            ):
                continue
            z.write(f, top + name)
    part.replace(out)
    print(f"{out}, {out.stat().st_size / 1e6:.0f} MB")


READ_ME = """WINDHALOS

1. Unzip the whole folder first (right-click the zip, "Extract All").
2. Double-click Windhalos.exe.
   If Windows says "Windows protected your PC": click "More info", then "Run anyway". The game is not signed.
   If Windows asks about the network: click "Allow".
3. To join a friend: type your name, click "Join a world", type the invite code, click "Join".

Keys: W A S D and mouse, Shift runs, Space jumps, V microphone on/off, Enter chat, Tab who is here, Esc menu, F3 FPS.
If the game does not open: install the newest driver of your graphics card.
Everybody needs the same version of the game. Made with the Godot Engine, godotengine.org/license. Other sources: CREDITS.md
"""


def main() -> None:
    args = sys.argv[1:]
    game = GAME
    if args[:1] == ["--game"]:  # another copy of game/ with its own data
        game = Path(args[1]).resolve()
        args = args[2:]
    word = args.pop(0) if args and not args[0].startswith("--") else "play"
    if word not in ("play", "setup", "land", "check", "friends", "package"):
        sys.exit(__doc__)
    if word == "land":
        return build_land()
    if word == "package":
        return package()
    if game == GAME:
        setup()
    if word == "setup":
        return print("Everything is ready. Start with: uv run play.py")
    if word == "check":
        run(args or ["--many", "200", "--seconds", "20"], ["--headless", "--fixed-fps", "120", "--script", "res://crowd.gd"], game)
    if word == "friends":
        run(args, ["--headless", "--script", "res://net/check.gd"], game)
    test = [
        "--position",
        "40,40",
        "--disable-vsync",
        "--audio-driver",
        "Dummy",
    ]  # tests: a small silent window that takes neither mouse nor focus
    if "--pics" in args or "--measure" in args:
        run(args, ["--resolution", "640x360", *test], game)
    if "--tour" in args or "--meet" in args:
        run(args, ["--resolution", "1280x720", *test], game)
    run(args, ["--fullscreen"], game)


if __name__ == "__main__":
    main()
