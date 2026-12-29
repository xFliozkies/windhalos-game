# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy==2.5.5", "scipy==1.18.1", "pillow==13.0.0", "ziglang==0.17.1"]
# ///
"""Windhalos: sets up whatever is missing, then starts the game. The same on Linux and Windows.

uv run play.py              play. The first time it downloads the engine and builds the land
uv run play.py setup        only set up
uv run play.py land         build the land again: only the parts whose scripts have changed (land all: every part from the beginning)
uv run play.py check        200 walkers cross the world without a picture; must report 0 stops without a reason and 0 falls through the land
uv run play.py friends      a host and 5 guests play together without a picture (--code 1: over the internet, by invite code)
uv run play.py materials    does everything people made say what it is made of and how it is made, and can one get it? Also: materials FILE.json, for a set not in the game yet
uv run play.py remembrance  the quest of the desert without a picture: its rules, saving and playing together
uv run play.py --quest hall begins Remembrance at that stage, for a try: idle, tablet, veyrath, dunes, oasis, seal, hall ... Never touches your own journey
uv run play.py world NAME   a copy of the whole world in worlds/NAME on its own branch world/NAME, to change without touching the real one
uv run play.py town         the test place of the houses: walk round them. With --pics or --measure: see game/town/test.gd. --check 1: walkers go through every door and up every stair
uv run play.py share        puts the finished land on GitHub, so that nobody else has to build it (for the owner; needs gh)
uv run play.py package      builds/Windhalos-Windows.zip: the finished game for friends. Unzip, double-click Windhalos.exe
uv run play.py publish      offers the state of main to all players through their launcher. GitHub does it by itself after its checks
uv run play.py launcher     the test of the launcher: updates, broken downloads, a power cut in the middle. Must say "All good." Its pictures: launcher/README.md
uv run play.py launcher --show  opens the launcher itself, to look at it and to play from there
uv run play.py --pics DIR   anything that begins with -- goes to the game (see game/main.gd)
"""

import gzip, hashlib, io, json, os, platform, re, shutil, subprocess, sys, tempfile, time, tokenize, urllib.request, zipfile, zlib
from concurrent.futures import FIRST_COMPLETED, ThreadPoolExecutor, wait
from pathlib import Path

ROOT = Path(__file__).resolve().parent
COPY = ROOT.parent.name == "worlds" and (ROOT.parent.parent / "play.py").exists()  # this is a copy made by "world"
HOME = ROOT.parent.parent if COPY else ROOT
GAME, LAND, LOCAL = ROOT / "game", ROOT / "land", HOME / ".local"  # all copies share one engine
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


def meaning(path: Path) -> bytes:
    """A script without its comments and empty lines: only when this changes, the land can change. Every other file as it is."""
    text = path.read_bytes().replace(b"\r\n", b"\n") if path.suffix in (".py", ".c", ".gd", ".json") else path.read_bytes()
    if path.suffix == ".c":
        keep = lambda m: " " if m[0].startswith("/") else m[0]  # noqa: E731
        plain = re.sub(r"""/\*.*?\*/|//[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'""", keep, text.decode(), flags=re.S)
        return "\n".join(line.rstrip() for line in plain.split("\n") if line.strip()).encode()
    if path.suffix != ".py":
        return text
    lines = text.decode().split("\n")
    code = set()  # lines that hold more than a comment
    for t in tokenize.generate_tokens(io.StringIO(text.decode()).readline):
        if t.type == tokenize.COMMENT:
            lines[t.start[0] - 1] = lines[t.start[0] - 1][: t.start[1]].rstrip()
        elif t.type not in (tokenize.NL, tokenize.NEWLINE, tokenize.INDENT, tokenize.DEDENT, tokenize.ENDMARKER):
            code.update(range(t.start[0], t.end[0] + 1))
    return "\n".join(lines[n - 1] for n in sorted(code)).encode()


def packing() -> list[Path]:
    """What the packed pictures are made from: the script, the list, and the pictures themselves as far as they do not come from the land."""
    listed = (GAME / "packed.txt").read_text(encoding="utf-8").split()
    return [GAME / "pack.gd", GAME / "packed.txt", *(GAME / name for name in listed if not name.startswith("data/"))]


def fingerprint() -> str:
    """Changes when a script that builds the land changes, so the land is built again after a git pull. Comments do not count."""
    h = hashlib.sha256()
    files = {f.relative_to(ROOT).as_posix(): f for f in [*LAND.rglob("*.py"), *LAND.rglob("*.c"), GAME / "build.gd", *packing()]}
    for name, f in sorted(files.items()):
        h.update(name.encode() + b"\0" + meaning(f) + b"\0")
    return h.hexdigest()


def land_is_old() -> bool:
    """Whether the scripts have changed since the land was built."""
    stamp = GAME / "data" / "stamp.txt"
    return not stamp.exists() or stamp.read_text().strip() != fingerprint()


# What each part of the land has made is kept in .local/kept/, with a note of every file the script has read (tools/job.py finds that out by itself).
# As long as all of them are the same, the part is taken from there and not made again. Files are named by their content, all copies of the world share them.
KEPT = LOCAL / "kept"
AGAIN = False  # land all: make everything new


def tools_used() -> str:
    """The versions of what the scripts are made with: a part made with others does not count."""
    return VERSION + " ".join(re.findall(r"# dependencies.*", Path(__file__).read_text(encoding="utf-8"))) + sys.version.split()[0]


def content(name: str) -> str:
    """What stands in a file of the project; "" if it is not there."""
    path = ROOT / name
    if not path.is_file():
        return ""
    return digest(path) if name.startswith("game/data/") else hashlib.sha256(meaning(path)).hexdigest()


def take(job: str) -> bool:
    """Brings what a part has made before, if nothing it needs has changed since."""
    for note in sorted(
        (KEPT / "notes").glob(job.replace("/", "-").replace(" ", "-") + "~*.json"), key=lambda f: f.stat().st_mtime, reverse=True
    ):
        try:
            d = json.loads(note.read_text(encoding="utf-8"))
            if d["tools"] != tools_used() or any(content(name) != was for name, was in d["reads"].items()):
                continue
            for name, sha in d["writes"].items():
                target = ROOT / name
                shutil.copyfile(KEPT / "files" / sha, target)
                if digest(target) != sha:
                    raise OSError(f"{name} is damaged")
            os.utime(note)
            return True
        except (OSError, ValueError, KeyError):  # another copy has just thrown it away, or it is damaged: make it new
            continue
    return False


def keep(job: str, reads: list[str], writes: list[str], began: float) -> None:
    """Puts what a part has made into .local/kept/."""
    if any((ROOT / name).stat().st_mtime >= began for name in reads if not name.startswith("game/data/")):
        return  # somebody has changed a script while it ran: nobody knows what this was made from
    (KEPT / "files").mkdir(parents=True, exist_ok=True)
    (KEPT / "notes").mkdir(exist_ok=True)
    made = {}
    for name in writes:
        if not (ROOT / name).exists():
            continue
        sha = made[name] = digest(ROOT / name)
        if not (KEPT / "files" / sha).exists():
            part = KEPT / "files" / f"{sha}.{os.getpid()}.part"
            shutil.copyfile(ROOT / name, part)
            part.replace(KEPT / "files" / sha)
        os.utime(KEPT / "files" / sha)
    d = {"tools": tools_used(), "reads": {name: content(name) for name in reads}, "writes": made}
    of = hashlib.sha256(json.dumps([d["tools"], d["reads"]]).encode()).hexdigest()[:16]
    note = KEPT / "notes" / f"{job.replace('/', '-').replace(' ', '-')}~{of}.json"
    part = note.with_suffix(f".{os.getpid()}.part")
    part.write_text(json.dumps(d, indent=1), encoding="utf-8")
    part.replace(note)


def tidy() -> None:
    """Of each part the last two stay, and the files that belong to them."""
    notes = {}
    for f in sorted((KEPT / "notes").glob("*.json"), key=lambda f: f.stat().st_mtime, reverse=True):
        notes.setdefault(f.name.split("~")[0], []).append(f)
    for some in notes.values():
        for f in some[2:]:
            f.unlink(missing_ok=True)
    used = {sha for some in notes.values() for f in some[:2] for sha in json.loads(f.read_text(encoding="utf-8"))["writes"].values()}
    for f in (KEPT / "files").iterdir():
        if f.name not in used and time.time() - f.stat().st_mtime > 3600:  # a younger one may belong to a copy that builds at this moment
            f.unlink(missing_ok=True)


def make(job: str) -> bool:
    """Runs one script of land/, for example "ground fine", or of the red land: "red/isle_ground". False: nothing had changed."""
    if not AGAIN and take(job):
        return False
    name, *args = job.split()
    began = time.time()
    if job == "engine pictures":
        return pack_pictures(job, began)
    if name == "engine":
        return make_meshes(job, args[0], began)
    land = "dune" if name.startswith("dune/") else "red" if name.startswith("red/") and name != "red/range" else "highland"
    with tempfile.TemporaryDirectory() as folder:
        notes = Path(folder) / "notes.json"
        r = subprocess.run(
            [sys.executable, "-B", str(ROOT / "tools" / "job.py"), str(ROOT), str(notes), str(LAND / f"{name}.py"), *args],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            env={
                **os.environ,
                "PYTHONUTF8": "1",
                "PYTHONPATH": os.pathsep.join([str(LAND), str(LAND / "red"), str(LAND / "dune")]),
                "LAND": land,
            },
        )
        if r.returncode:
            raise RuntimeError(f"land/{job}\n{r.stdout}{r.stderr}")
        d = json.loads(notes.read_text(encoding="utf-8"))
    keep(job, d["reads"], d["writes"], began)
    return True


MESHES = {  # what build.gd makes for the engine: from which files, which files
    "highland": (("ground.bin", "range.bin"), ("ground.res", "ground_where.res", "range.res", "range_solid.res"), ()),
    "red": (
        ("ground.bin", "isle.bin"),
        ("ground.res", "ground_where.res", "isle.res", "isle_solid.res", "buildings.res", "flora.res"),
        ("wrath", "flora"),
    ),
    "dune": (
        ("ground.bin", "rocks.bin", "houses.bin", "plants.bin"),
        ("ground.res", "ground_where.res", "rocks.res", "houses.res", "plants.res"),
        (),
    ),
}


def make_meshes(job: str, land: str, began: float) -> bool:
    """The last step: the engine turns the points into meshes with coarser levels."""
    sources, results, assets = MESHES[land]
    folder = f"game/data/{land}/"
    r = subprocess.run(
        [engine(), "--headless", "--path", GAME, "--script", "res://build.gd", "--", land],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if not all((ROOT / folder / f).exists() for f in results):
        raise RuntimeError("The engine could not build the land:\n" + r.stdout + r.stderr)
    reads = ["game/build.gd", *(folder + f for f in sources)]
    reads += [f.relative_to(ROOT).as_posix() for a in assets for f in sorted((GAME / "assets" / a).glob("*.glb"))]
    keep(job, reads, [folder + f for f in results], began)
    return True


def pack_pictures(job: str, began: float) -> bool:
    """The engine packs the large pictures (game/packed.txt) for the graphics card: there they take a quarter of the memory."""
    r = subprocess.run(
        [engine(), "--headless", "--path", GAME, "--script", "res://pack.gd"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    made = sorted((GAME / "data" / "packed").glob("*.bin"))
    if r.returncode or not made:
        raise RuntimeError("The engine could not pack the pictures:\n" + r.stdout + r.stderr)
    reads = [f.relative_to(ROOT).as_posix() for f in packing()]
    reads += ["game/" + n for n in (GAME / "packed.txt").read_text(encoding="utf-8").split() if n.startswith("data/")]
    keep(job, reads, [f.relative_to(ROOT).as_posix() for f in made], began)
    return True


# What has to be there before a script can begin; the longest ones first. Three at a time
STEPS = {
    "red/sculpt": (),
    "red/range": (),
    "ground far": (),
    "ground fine": ("ground far", "red/range"),
    "red/isle_ground": ("red/sculpt",),
    "places": ("ground fine",),
    "mesh": ("ground fine",),
    "cliffs": ("ground fine",),
    "red/isle_mesh": ("red/isle_ground",),
    "red/isle_places": ("red/isle_ground",),
    "red/village": ("red/isle_ground",),
    "red/flora": ("red/isle_ground",),
    "red/cracks": (),
    "textures": (),
    "heather": (),
    "juniper": (),
    "crown": ("places",),
    "rock": ("ground fine", "red/range"),
    "engine pictures": ("textures",),
    "engine highland": ("mesh", "red/range", "rock"),
    "engine red": ("red/sculpt", "red/isle_mesh"),
    "dune/dune_ground": (),
    "dune/dune_mesh": ("dune/dune_ground",),
    "dune/dune_rocks": ("dune/dune_ground",),
    "dune/dune_flora": ("dune/dune_rocks",),
    "dune/dune_village": ("dune/dune_ground",),
    "engine dune": ("dune/dune_mesh", "dune/dune_rocks", "dune/dune_flora", "dune/dune_village"),
}


def make_all(jobs: list[str]) -> None:
    """Runs the scripts, each as soon as what it needs is there."""
    began, done, running, new = time.time(), set(), {}, 0
    with ThreadPoolExecutor(3) as pool:
        try:
            while len(done) < len(jobs):
                for job in jobs:
                    ready = all(need in done or need not in jobs for need in STEPS[job])
                    if len(running) < 3 and ready and job not in done and job not in running.values():
                        running[pool.submit(make, job)] = job
                for f in wait(running, return_when=FIRST_COMPLETED).done:
                    new += f.result()
                    done.add(running.pop(f))
                    print(f"  {len(done)} of {len(jobs)} parts are ready, {new} of them new, {time.time() - began:.0f} seconds", flush=True)
        except BaseException:
            pool.shutdown(wait=True, cancel_futures=True)
            raise


def build_land() -> None:
    """Builds the land. Parts whose scripts have not changed are taken from .local/kept/."""
    try:
        import numpy, PIL, scipy, ziglang  # noqa: F401
    except ImportError:
        sys.exit("Please start with: uv run play.py")
    data = GAME / "data"
    data.mkdir(exist_ok=True)
    state = fingerprint()
    # remove, never write over: another copy of the game may share these files
    for old in list(data.iterdir()):
        shutil.rmtree(old) if old.is_dir() else old.unlink(missing_ok=True)
    for name in MESHES:
        (data / name).mkdir()
    (data / "packed").mkdir()
    (data / ".gdignore").touch()
    began = time.time()
    print(
        "Building the land. The first time this takes up to a quarter of an hour, later only what has changed is made again ...", flush=True
    )
    r = subprocess.run(
        [sys.executable, "-B", str(LAND / "compiled.py")], capture_output=True, text=True, encoding="utf-8", errors="replace"
    )
    if r.returncode:  # first, so that no two scripts compile at the same time
        sys.exit(r.stdout + r.stderr)
    try:
        make_all(list(STEPS))
    except RuntimeError as e:
        sys.exit(str(e))
    for name in MESHES:  # only the build needed them
        for big in (
            "rocks.bin",
            "houses.bin",
            "plants.bin",
            "ground.bin",
            "isle.bin",
            "range.bin",
            "isle.npz",
            "range.npz",
            "before.npz",
            "far_before.f32",
            "far_solid.f32",
        ):
            (data / name / big).unlink(missing_ok=True)
    (data / "stamp.txt").write_text(state + "\n")  # if a script has changed meanwhile, the next start builds again
    tidy()
    print(f"The land is ready, {time.time() - began:.0f} seconds.", flush=True)


# The finished land lies on GitHub, in the release "land": every file once, named by its content, and for each state of the scripts a list of what belongs to it.
# So an update brings only the files that have changed, and whoever changes the land builds it as before.
REPO = "xFliozkies/windhalos-game"
SHARED = f"https://github.com/{REPO}/releases/download/land/"


def digest(path: Path) -> str:
    with open(path, "rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def list_name() -> str:
    return f"land-{fingerprint()[:16]}.json"


def fetch_land() -> bool:
    """Downloads the finished land for exactly these scripts. False: there is none, or it did not work; then it has to be built. WINDHALOS_BUILD=1: always build."""
    if os.environ.get("WINDHALOS_BUILD"):
        return False
    try:
        with urllib.request.urlopen(SHARED + list_name(), timeout=20) as r:
            files = json.load(r)
    except (OSError, ValueError):
        return False
    data = GAME / "data"
    data.mkdir(exist_ok=True)
    (data / ".gdignore").touch()
    (data / "stamp.txt").write_text("")  # until all is there
    missing = [n for n, f in files.items() if not (data / n).exists() or digest(data / n) != f["sha256"]]
    size = sum(files[n]["packed"] for n in missing)
    print(f"Downloading the finished land, {size / 1e6:.0f} MB ...", flush=True)
    got, told = 0, 0

    def one(name: str) -> None:
        nonlocal got, told
        target = data / name
        target.parent.mkdir(exist_ok=True)
        part = target.with_name(target.name + ".part")
        unpack, h = zlib.decompressobj(31), hashlib.sha256()
        with urllib.request.urlopen(SHARED + files[name]["sha256"][:32] + ".gz", timeout=60) as source, open(part, "wb") as out:
            while block := source.read(1 << 20):
                plain = unpack.decompress(block)
                h.update(plain)
                out.write(plain)
                got += len(block)
                if got * 10 // max(size, 1) > told:
                    told = got * 10 // size
                    print(f"  {told * 10} %", flush=True)
        if h.hexdigest() != files[name]["sha256"]:
            raise OSError(f"{name} is damaged")
        part.replace(target)

    try:
        with ThreadPoolExecutor(4) as pool:
            list(pool.map(one, missing))
    except (OSError, zlib.error) as e:
        print(f"That did not work ({e}). The land is built here instead.", flush=True)
        return False
    for f in [f for f in data.rglob("*") if f.is_file()]:  # what an older land has left behind
        if f.relative_to(data).as_posix() not in (*files, ".gdignore", "stamp.txt", "world.txt"):
            f.unlink()
    (data / "stamp.txt").write_text(fingerprint() + "\n")
    print("The land is ready.", flush=True)
    return True


def share() -> None:
    """Puts the land that is built here on GitHub. Do it before the scripts come into main, then the others find it there."""
    setup()
    data = GAME / "data"
    gh = lambda *args: subprocess.run(["gh", *args, "--repo", REPO], capture_output=True, text=True, encoding="utf-8")  # noqa: E731
    there = gh("release", "view", "land", "--json", "assets", "--jq", ".assets[].name")
    if there.returncode:
        note = "Files for play.py, which downloads them by itself. To play, take the newest release of the game instead."
        made = gh("release", "create", "land", "--prerelease", "--target", "main", "--title", "The finished land", "--notes", note)
        if made.returncode:
            sys.exit(made.stderr)
    known = set(there.stdout.split())
    folder = LOCAL / "share"
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    names = [f for f in sorted(data.rglob("*")) if f.is_file() and f.suffix != ".npz"]
    names = [f for f in names if f.name not in (".gdignore", "stamp.txt", "world.txt")]

    def pack(f: Path) -> tuple[str, dict]:
        b = gzip.compress(f.read_bytes(), 6, mtime=0)
        sha = digest(f)
        if sha[:32] + ".gz" not in known:
            (folder / (sha[:32] + ".gz")).write_bytes(b)
        return f.relative_to(data).as_posix(), {"sha256": sha, "packed": len(b)}

    with ThreadPoolExecutor(4) as pool:
        files = dict(pool.map(pack, names))
    new = sorted(folder.iterdir())
    print(f"{len(files)} files, {len(new)} of them new, {sum(f.stat().st_size for f in new) / 1e6:.0f} MB to send ...", flush=True)
    (folder / list_name()).write_text(json.dumps(files, indent=1), newline="\n")
    for some in (new, [folder / list_name()]):  # the list last: whoever finds it finds everything
        sent = gh("release", "upload", "land", *map(str, some), "--clobber") if some else None
        if sent and sent.returncode:
            sys.exit(sent.stderr)
    shutil.rmtree(folder)
    print(f"The land {list_name()} is on GitHub.")


def git(*args: str, folder: Path = ROOT) -> subprocess.CompletedProcess:
    """Runs git. GitHub Desktop on Windows brings its own, which no terminal finds by itself."""
    program = shutil.which("git")
    if not program and WINDOWS:
        desktop = Path(os.environ.get("LOCALAPPDATA", "")) / "GitHubDesktop"
        found = sorted(desktop.glob("app-*/resources/app/git/cmd/git.exe"), key=lambda f: f.stat().st_mtime)
        program = str(found[-1]) if found else None
    if not program:
        return subprocess.CompletedProcess(args, 127, "", "Git is not installed.")
    env = {**os.environ, "GIT_TERMINAL_PROMPT": "0"}  # never wait for a password nobody sees
    return subprocess.run([program, *args], cwd=folder, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")


def guard() -> None:
    """Switches on tools/hooks: nobody commits to main by accident. Only in this folder's own git, and only if it has no hooks of its own."""
    top = git("rev-parse", "--show-toplevel")
    if top.returncode == 0 and Path(top.stdout.strip()).resolve() == ROOT and not git("config", "core.hooksPath").stdout.strip():
        git("config", "core.hooksPath", "tools/hooks")


def world(name: str) -> None:
    """A copy of the world in worlds/NAME on the branch world/NAME. If that branch is already on GitHub, somebody else's world."""
    if COPY:
        sys.exit(f"This folder is already a copy. Make the next one in {HOME}")
    if not re.fullmatch(r"[a-z0-9][a-z0-9-]{0,39}", name):
        sys.exit("Give the world a name of small letters, digits and -, for example: uv run play.py world red-canyon")
    folder, branch = ROOT / "worlds" / name, f"world/{name}"
    if folder.exists():
        sys.exit(f"This world is already here: {folder}")
    if git("rev-parse", "--git-dir").returncode:
        sys.exit("A copy needs Git and a cloned project, not a downloaded ZIP. Get it with GitHub Desktop: File, Clone repository.")
    if git("fetch", "origin").returncode:
        print("GitHub does not answer, so the copy is made from what is on this computer.", flush=True)
    if git("show-ref", "--verify", f"refs/heads/{branch}").returncode == 0:
        made = git("worktree", "add", str(folder), branch)
    elif git("show-ref", "--verify", f"refs/remotes/origin/{branch}").returncode == 0:
        made = git("worktree", "add", "--track", "-b", branch, str(folder), f"origin/{branch}")
    else:
        here, there = (git("rev-parse", "--verify", "-q", f"refs/{r}/main").returncode == 0 for r in ("heads", "remotes/origin"))
        ahead = here and there and git("merge-base", "--is-ancestor", "main", "origin/main").returncode != 0
        newest = "origin/main" if there and not ahead else "main" if here else "HEAD"
        made = git("worktree", "add", "--no-track", "-b", branch, str(folder), newest)
    if made.returncode:
        sys.exit("Git could not make the copy:\n" + made.stderr)
    guard()
    for part in ("data", "addons"):  # what is already built and downloaded; real copies, so that nothing in the copy can reach the original
        if (GAME / part).exists():
            shutil.copytree(GAME / part, folder / "game" / part, dirs_exist_ok=True)
    print(f"""The world "{name}" is ready.
  folder  {folder}
  branch  {branch}
Work only in that folder. Play it there with: uv run play.py   (Windows: double-click play.bat there)""")


def setup() -> None:
    engine()
    link()
    guard()
    if land_is_old() and not fetch_land():
        build_land()
    # who joins another player needs the same land: net/session.gd compares the second line and names the first
    (GAME / "data" / "world.txt").write_text(f"{ROOT.name if COPY else 'main'}\n{fingerprint()}\n", newline="\n")


def materials(files: list[str]) -> None:
    """The rule of game/materials/README.md. Stops here if it is broken."""
    if code := subprocess.run([sys.executable, str(ROOT / "tools/materials.py"), *files]).returncode:
        sys.exit(code)


def run(args: list[str], engine_args: list[str], game: Path) -> None:
    """Starts the game and becomes it."""
    env = dict(os.environ)
    if not WINDOWS:
        # Linux keeps what a program gives back, for the next time: after the loading that was half a gigabyte nobody uses. So large pieces go back at once
        env.setdefault("MALLOC_ARENA_MAX", "4")
        env.setdefault("MALLOC_MMAP_THRESHOLD_", "1048576")
        env.setdefault("MALLOC_TRIM_THRESHOLD_", "1048576")
        # On a laptop with two graphics chips Linux gives a program the weak one, so the NVIDIA card has to be asked for.
        # Everywhere else, and on Windows, the engine takes the strongest one by itself. CARD=intel: the chip in the processor, for tests
        nvidia = "/usr/share/vulkan/icd.d/nvidia_icd.json"
        if env.get("CARD") == "intel":
            env["VK_DRIVER_FILES"] = "/usr/share/vulkan/icd.d/intel_icd.json"
        elif os.path.exists(nvidia) and os.path.exists("/dev/nvidia0"):
            env.update(__NV_PRIME_RENDER_OFFLOAD="1", __GLX_VENDOR_LIBRARY_NAME="nvidia", VK_DRIVER_FILES=nvidia)
    command = [str(engine()), "--path", ".", *engine_args, "--", *args]
    if WINDOWS:
        # the engine for Windows only writes into a pipe, never straight into a terminal: pass every line on, or nobody sees the result of a test
        with subprocess.Popen(command, cwd=game, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as p:
            for line in p.stdout:
                print(line.decode("utf-8", "replace").rstrip(), flush=True)
        sys.exit(p.returncode)
    sys.stdout.flush()
    os.chdir(game)
    os.execve(command[0], command, env)


def town_check(args: list[str], game: Path) -> None:
    """The test of the houses. Each of the larger houses in an engine of its own, the four on the slopes together in one more. Two at a time: each takes up to 3 GB of memory."""
    command = [
        str(engine()),
        "--path",
        ".",
        "--headless",
        "--fixed-fps",
        "120",
        "--script",
        "res://town/check.gd",
        "--",
        *args,
    ]
    parts = {1: ["--houses", "1"], 2: ["--houses", "2"], 3: ["--houses", "0,3"], 4: ["--houses", "4,5,6,7"], 5: ["--places", "1"]}
    if {"--houses", "--eyes", "--places"} & set(args):  # only some of it, in one engine
        parts = {1: []}

    def part(i: int) -> bool:  # each line as it comes, up to the verdict: closing such an engine tidily would take another minute
        with subprocess.Popen([*command, *parts[i]], cwd=game, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as p:
            for raw in p.stdout:
                line = raw.decode("utf-8", "replace").rstrip()
                if line:
                    print(f"{i} | {line}", flush=True)
                if line == "All good." or line.endswith(" faults") or "SCRIPT ERROR" in line:
                    p.kill()
                    return line == "All good."
        return False

    with ThreadPoolExecutor(2) as pool:
        good = all(list(pool.map(part, parts)))
    print("All parts: " + ("All good." if good else "faults, see above."))
    sys.exit(0 if good else 1)


def contents() -> dict[str, Path | bytes]:
    """Everything a player gets, by its place in the folder: the launcher (launcher/), which lies beside the engine, and the game in game/."""
    files: dict[str, Path | bytes] = {
        "Windhalos.exe": engine("Windows"),
        "READ ME FIRST.txt": READ_ME.replace("\n", "\r\n").encode(),
        "game/override.cfg": b"[display]\nwindow/size/mode=3\n",  # fills the screen, like --fullscreen
    }
    for f in sorted((ROOT / "launcher").rglob("*")):
        name = f.relative_to(ROOT / "launcher").as_posix()
        if f.is_file() and not name.startswith(".godot/") and f.suffix not in (".uid", ".import", ".md"):
            files[name] = f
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
        files["game/" + name] = f
    return files


def version(files: dict[str, Path | bytes]) -> dict:
    """The list that says what a version consists of, and where each file can be fetched (launcher/README.md):
    from Git at exactly this commit, from the release "land", or, what is in neither, from the release "live"."""
    commit, when = git("log", "-1", "--format=%H %ct").stdout.split()
    tracked = set(git("-c", "core.quotepath=off", "ls-files").stdout.splitlines())
    log = git("log", "--first-parent", "-30", "--format=%ct%x1f%s%x1f%b%x1e").stdout.split("\x1e")
    news = []
    for entry in log:
        if entry.count("\x1f") != 2:
            continue
        t, subject, body = entry.strip("\n").split("\x1f")
        title = body.strip().split("\n")[0] if subject.startswith("Merge pull request") else subject  # there the title of the pull request
        if title:
            news.append({"time": int(t), "title": title})
    protocol = int(re.search(r"^const PROTOCOL := (\d+)", (GAME / "net/session.gd").read_text(encoding="utf-8"), re.M)[1])

    def one(item: tuple[str, Path | bytes]) -> tuple[str, dict]:
        name, what = item
        sha = hashlib.sha256(what).hexdigest() if isinstance(what, bytes) else digest(what)
        size = len(what) if isinstance(what, bytes) else what.stat().st_size
        place = what.relative_to(ROOT).as_posix() if isinstance(what, Path) and what.is_relative_to(ROOT) else ""
        if place in tracked:
            return name, {"sha256": sha, "size": size, "packed": size, "from": "git", "name": place}
        return name, {"sha256": sha, "size": size, "packed": size, "from": "live", "name": sha[:32] + ".gz", "gz": True}

    with ThreadPoolExecutor(4) as pool:
        listed = dict(pool.map(one, files.items()))
    return {"format": 1, "commit": commit, "time": int(when), "protocol": protocol, "news": news, "files": listed}


def remembrance() -> None:
    """All tests of the quest, game/remembrance/test_*.gd, at the same time. One that needs the land says so: "# needs the land"; of those only two at once.
    One whose halves do not need each other names them, "# parts: first second", and is run once for each.
    One that measures time says "# alone" and runs after all others: beside them it would measure how full the computer is."""
    tests = sorted((GAME / "remembrance").glob("test_*.gd"))

    def one(test: Path, part: str) -> tuple[str, bool]:
        command = [
            str(engine()),
            "--headless",
            "--path",
            str(GAME),
            "--script",
            f"res://remembrance/{test.name}",
            *(["--", part] if part else []),
        ]
        began = time.time()
        try:
            r = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300)
            text, good = r.stdout.decode("utf-8", "replace"), r.returncode == 0
        except subprocess.TimeoutExpired as e:
            text, good = (e.stdout or b"").decode("utf-8", "replace") + "\nIt did not come to an end.", False
        good = good and "SCRIPT ERROR" not in text  # the engine goes on after an error in a script and may still end with 0
        return f"---- {test.name} {part}, {time.time() - began:.1f} seconds: {'good' if good else 'FAULTS'}\n{text.strip()}", good

    alone = [t for t in tests if re.search(r"^# alone", t.read_text(encoding="utf-8"), re.M)]
    with ThreadPoolExecutor(8) as light, ThreadPoolExecutor(2) as heavy:
        runs = []
        for t in tests:
            if t in alone:
                continue
            text = t.read_text(encoding="utf-8")
            parts = re.search(r"^# parts: (.+)$", text, re.M)
            for part in parts[1].split() if parts else [""]:
                runs.append((heavy if "# needs the land" in text else light).submit(one, t, part))
        done = [f.result() for f in runs]
    done += [one(t, "") for t in alone]
    for text, _ in done:
        print(text, flush=True)
    if not done or not all(good for _, good in done):
        sys.exit("Remembrance has faults.")
    print("All good.")


def show_launcher() -> None:
    """Opens the launcher as a player sees it; Play starts the game of this folder."""
    env = dict(os.environ)
    if not WINDOWS:
        # On a laptop with two graphics chips the engine tries both first, and the driver of one complains about the other. The one in the processor is enough here
        env.setdefault("DRI_PRIME", "0")
    sys.exit(subprocess.run([str(engine()), "--path", str(ROOT / "launcher")], env=env).returncode)


def package() -> None:
    """The finished game for Windows in one zip. Nothing has to be installed: the engine, started in a folder with a project.godot, plays that project: the launcher."""
    setup()
    out = ROOT / "builds" / "Windhalos-Windows.zip"
    out.parent.mkdir(exist_ok=True)
    part = out.with_suffix(".part")
    print("Packing the game for Windows ...", flush=True)
    files = contents()
    with zipfile.ZipFile(part, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as z:
        for name, what in files.items():
            if isinstance(what, bytes):
                z.writestr("Windhalos/" + name, what)
            else:
                z.write(what, "Windhalos/" + name)
        z.writestr("Windhalos/version.json", json.dumps(version(files)))
    part.replace(out)
    print(f"{out}, {out.stat().st_size / 1e6:.0f} MB")


def publish() -> None:
    """Offers the state of main to all players. GitHub does this by itself after its checks (.github/workflows/check.yml).
    Only what is neither in Git nor in the release "land" has to be sent, so that is little; then the list, last."""
    if git("status", "--porcelain").stdout.strip():
        sys.exit("There are changes that are not committed. Players would get something nobody can find again.")
    if git("merge-base", "--is-ancestor", "HEAD", "origin/main").returncode:
        sys.exit("Only what is in main on GitHub is published.")
    setup()
    gh = lambda *args: subprocess.run(["gh", *args, "--repo", REPO], capture_output=True, text=True, encoding="utf-8")  # noqa: E731
    try:
        with urllib.request.urlopen(SHARED + list_name(), timeout=20) as r:
            land = {f["sha256"]: f["packed"] for f in json.load(r).values()}
    except OSError:
        sys.exit("The land of this version is not on GitHub. The owner runs first: uv run play.py share")
    assets = gh("release", "view", "live", "--json", "assets")
    if assets.returncode:
        if "not found" not in assets.stderr:
            sys.exit(assets.stderr)
        note = "Files for the launcher, which fetches them by itself. To play, take the newest release of the game instead."
        made = gh("release", "create", "live", "--prerelease", "--target", "main", "--title", "Updates for the launcher", "--notes", note)
        if made.returncode:
            sys.exit(made.stderr)
        assets = gh("release", "view", "live", "--json", "assets")
    there = {a["name"]: a["size"] for a in json.loads(assets.stdout)["assets"]}
    folder = LOCAL / "publish"
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    if "latest.json" in there:  # two merges shortly after each other: the older one must not win
        got = gh("release", "download", "live", "--pattern", "latest.json", "--dir", str(folder))
        if got.returncode:
            sys.exit(got.stderr)
        before = json.loads((folder / "latest.json").read_text(encoding="utf-8"))["commit"]
        if before == git("rev-parse", "HEAD").stdout.strip() or not git("merge-base", "--is-ancestor", "HEAD", before).returncode:
            return print("Players already have this version, or a newer one.")
    files = contents()
    listed = version(files)
    new = {}
    for name, f in listed["files"].items():
        if f["from"] != "live":
            continue
        if f["sha256"] in land:
            f.update({"from": "land", "packed": land[f["sha256"]]})
            continue
        if f["name"] not in there:
            what = files[name]
            packed = gzip.compress(what if isinstance(what, bytes) else what.read_bytes(), 9, mtime=0)
            (folder / f["name"]).write_bytes(packed)
            new[f["name"]] = folder / f["name"]
            there[f["name"]] = len(packed)
        f["packed"] = there[f["name"]]
    made_here = ("game/data/world.txt", "game/data/.gdignore")
    lost = [n for n, f in listed["files"].items() if n.startswith("game/data/") and f["from"] == "live" and n not in made_here]
    if lost:
        sys.exit("The land here is not the one on GitHub: " + ", ".join(lost[:5]))
    (folder / "latest.json").write_text(json.dumps(listed), encoding="utf-8", newline="\n")
    print(
        f"{len(listed['files'])} files, {len(new)} of them to send, {sum(f.stat().st_size for f in new.values()) / 1e6:.0f} MB ...",
        flush=True,
    )
    for some in (list(new.values()), [folder / "latest.json"]):  # the list last: whoever finds it finds everything
        sent = gh("release", "upload", "live", *map(str, some), "--clobber") if some else None
        if sent and sent.returncode:
            sys.exit(sent.stderr)
    shutil.rmtree(folder)
    print(f"Players are offered {listed['commit'][:7]} now.")


READ_ME = """WINDHALOS

1. Unzip the whole folder first (right-click the zip, "Extract All").
2. Double-click Windhalos.exe, then click "Play".
   If Windows says "Windows protected your PC": click "More info", then "Run anyway". The game is not signed.
   If Windows asks about the network: click "Allow".
3. To join a friend: type your name, click "Join a world", type the invite code, click "Join".

Updates: when there is something new, the first window offers it. You decide: "Update" brings only what has changed, "Play" plays what you have.
Your settings are kept.

Keys: W A S D and mouse, Shift runs, Space jumps, V microphone on/off, Enter chat, Tab who is here, Esc menu, F3 FPS.
If the game does not open: install the newest driver of your graphics card.
Made with the Godot Engine, godotengine.org/license. Other sources: CREDITS.md
"""


def main() -> None:
    args = sys.argv[1:]
    game = GAME
    if args[:1] == ["--game"]:  # another copy of game/ with its own data
        game = Path(args[1]).resolve()
        args = args[2:]
    word = args.pop(0) if args and not args[0].startswith("--") else "play"
    if word not in (
        "play",
        "setup",
        "land",
        "check",
        "friends",
        "package",
        "share",
        "world",
        "materials",
        "town",
        "remembrance",
        "publish",
        "launcher",
    ):
        sys.exit(__doc__)
    if word == "world":
        return world(args[0] if args else "")
    if word == "materials":
        return materials(args)
    if word == "check":
        materials([])
    if word == "land":
        global AGAIN
        AGAIN = args == ["all"]
        return build_land()
    if word == "share":
        return share()
    if word == "package":
        return package()
    if word == "publish":
        return publish()
    if word == "launcher" and "--show" in args:
        return show_launcher()
    if word == "launcher":
        sys.exit(subprocess.run([sys.executable, str(ROOT / "tools/launcher.py"), str(engine())]).returncode)
    if game == GAME:
        setup()
    if word == "setup":
        return print("Everything is ready. Start with: uv run play.py")
    if word == "check":
        run(args or ["--many", "200", "--seconds", "20"], ["--headless", "--fixed-fps", "120", "--script", "res://crowd.gd"], game)
    if word == "friends":
        run(args, ["--headless", "--script", "res://net/check.gd"], game)
    if word == "town" and "--reached" in args:
        run(args, ["--headless", "--script", "res://town/reached.gd"], game)
    if word == "remembrance":
        return remembrance()
    if word == "town" and "--check" in args and not {"--map", "--sizes"} & set(args):
        return town_check(args, game)
    if word == "town" and "--check" in args:
        run(args, ["--headless", "--fixed-fps", "120", "--script", "res://town/check.gd"], game)
    scene = ["res://town/test.tscn"] if word == "town" else []
    test = [
        *scene,
        "--position",
        "40,40",
        "--disable-vsync",
        "--audio-driver",
        "Dummy",
    ]  # tests: a small silent window that takes neither mouse nor focus
    if "--pics" in args or "--measure" in args:
        run(args, ["--resolution", "640x360", *test], game)
    if (
        "--tour" in args
        or "--meet" in args
        or "--words" in args
        or "--quest-tour" in args
        or "--rite" in args
        or "--hom" in args
        or "--devtest" in args
        or "--skills" in args
    ):
        run(args, ["--resolution", "1280x720", *test], game)
    run(args, [*scene, "--fullscreen"], game)


if __name__ == "__main__":
    main()
