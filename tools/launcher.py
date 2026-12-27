"""The test of the launcher: a small made-up game, a small made-up GitHub on this computer, and everything that can go wrong with an update.

uv run play.py launcher     must say "All good." """

import gzip, hashlib, http.server, json, os, shutil, subprocess, sys, tempfile, threading, time
from pathlib import Path

ENGINE = Path(sys.argv[1])
ROOT = Path(__file__).resolve().parent.parent
faults = 0


def sha(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def noise(seed: str, size: int) -> bytes:
    return b"".join(hashlib.sha256(f"{seed}{i}".encode()).digest() for i in range(size // 32))


class GitHub(http.server.BaseHTTPRequestHandler):
    files: dict[str, bytes] = {}
    asked: list[str] = []
    broken: dict[str, int] = {}  # path: how often it still arrives damaged
    slow = 0.0
    protocol_version = "HTTP/1.1"

    def do_GET(self) -> None:
        GitHub.asked.append(self.path)
        body = GitHub.files.get(self.path)
        if body is None:
            self.send_response(404)
            self.send_header("Content-Length", "0")
            return self.end_headers()
        if GitHub.broken.get(self.path, 0) > 0:
            GitHub.broken[self.path] -= 1
            body = body[:-1] + bytes([body[-1] ^ 1])
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        try:
            for i in range(0, len(body), 65536):
                self.wfile.write(body[i : i + 65536])
                time.sleep(GitHub.slow)
        except OSError:
            pass  # the launcher broke off

    def log_message(self, *_: object) -> None:
        pass


def offer(game: dict[str, bytes], commit: str, when: int, protocol: int = 1) -> dict:
    """Puts a version on the made-up GitHub, as play.py publish does."""
    listed = {}
    for i, (name, b) in enumerate(sorted(game.items())):
        if i % 2 or name.endswith(".exe"):
            packed = gzip.compress(b)
            f = {"from": "live" if i % 4 else "land", "name": sha(b)[:32] + ".gz", "gz": True, "packed": len(packed)}
            GitHub.files[f"/{f['from']}/{f['name']}"] = packed
        else:
            f = {"from": "git", "name": name, "packed": len(b)}
            GitHub.files[f"/git/{commit}/" + name.replace(" ", "%20")] = b
        listed[name] = {"sha256": sha(b), "size": len(b), **f}
    v = {"format": 1, "commit": commit, "time": when, "protocol": protocol, "news": [{"time": when, "title": "News"}], "files": listed}
    GitHub.files["/live/latest.json"] = json.dumps(v).encode()
    return v


def install(home: Path, game: dict[str, bytes], v: dict) -> None:
    shutil.rmtree(home, ignore_errors=True)
    for name, b in game.items():
        (home / name).parent.mkdir(parents=True, exist_ok=True)
        (home / name).write_bytes(b)
    (home / "version.json").write_text(json.dumps(v))


def run(home: Path, url: str, do: str, program: Path = ENGINE) -> list[str]:
    command = [str(program), "--headless", "--path", str(ROOT / "launcher"), "--script", "res://ui/check.gd", "--"]
    command += ["--home", home.as_posix() + "/", "--from", url, "--do", do]
    try:
        p = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    except subprocess.TimeoutExpired as e:
        return ["TIMEOUT " + (e.stdout or b"").decode("utf-8", "replace")]
    out = p.stdout.decode("utf-8", "replace")
    if "SCRIPT ERROR" in out:
        print(out)
        return ["SCRIPT ERROR"]
    return [line.strip().removeprefix("STATE ") for line in out.splitlines() if line.startswith("STATE ")]


def is_(home: Path, game: dict[str, bytes]) -> bool:
    """Exactly this version and nothing else, but for what the player put there."""
    here = {f.relative_to(home).as_posix(): f.read_bytes() for f in home.rglob("*") if f.is_file()}
    for extra in ("version.json", "game/mine.txt", "Windhalos.exe.old"):
        here.pop(extra, None)
    return {n: b for n, b in here.items() if not n.startswith(".update/")} == game


def say(what: str, good: bool, more: object = "") -> None:
    global faults
    faults += not good
    print(f"{'good ' if good else 'FAULT'}  {what}" + (f"   {more}" if not good else ""), flush=True)


def main() -> None:
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), GitHub)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{server.server_port}/"
    old = {f"game/file {i}.bin": noise(f"old{i}", 400_000) for i in range(12)}
    old |= {"game/gone.txt": b"only in the old one", "game/same.bin": noise("same", 3_000_000), "Windhalos.exe": b"old program"}
    new = {n: b for n, b in old.items() if n != "game/gone.txt"}
    new |= {f"game/file {i}.bin": noise(f"new{i}", 900_000) for i in range(6)}
    new |= {
        "game/deep/er/new.txt": b"new",
        "game/empty a": b"",
        "game/deep/empty": b"",
        "game/twin a.bin": noise("twin", 50_000),
        "game/twin b.bin": noise("twin", 50_000),
    }
    new |= {"Windhalos.exe": b"new program"}
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        home = Path(t) / "a game with spaces"
        v1 = offer(old, "1" * 40, 1000)
        GitHub.files = {}
        v2 = offer(new, "2" * 40, 2000, protocol=2)

        install(home, old, v1)
        GitHub.asked = []
        s = run(home, url, "look")
        say("something new is offered, and says that friends need it too", s[0].startswith("ready") and s[0].endswith("1 false"), s)
        say(
            "nothing is downloaded and nothing changed without asking",
            GitHub.asked == ["/live/latest.json"] and is_(home, old),
            GitHub.asked,
        )

        (home / "game/mine.txt").write_text("a file of the player")
        s = run(home, url, "update")
        say("the update arrives", s[-1:] == ["done"] and is_(home, new), s)
        say("only what changed was fetched", not any("same" in a or sha(old["game/same.bin"])[:32] in a for a in GitHub.asked))
        say("a file of the player stays", (home / "game/mine.txt").exists())
        say(
            "afterwards everything is current, and nothing is left lying about",
            run(home, url, "look")[0].startswith("current")
            and not (home / ".update").exists()
            and not (home / "Windhalos.exe.old").exists(),
        )

        install(home, old, v1)
        GitHub.slow = 0.03
        s = run(home, url, "stop")
        GitHub.slow = 0.0
        kept = [f for f in (home / ".update").iterdir() if len(f.name) == 64]
        say(
            "broken off: the old game is untouched, what arrived is kept",
            s[-1:] == ["ready"] and is_(home, old) and len(kept) > 0,
            (s, len(kept)),
        )
        GitHub.asked = []
        s = run(home, url, "update")
        again = [a for a in GitHub.asked if any(k.name[:32] in a for k in kept)]
        say("the next time it goes on from there", s[-1:] == ["done"] and is_(home, new) and not again, (s, again))

        bad = next(k for k in GitHub.files if k.startswith("/git/" + "2" * 40))
        packed = next(k for k in GitHub.files if k.endswith(".gz") and k.startswith("/live/"))
        install(home, old, v1)
        GitHub.broken = {bad: 1, packed: 1}
        s = run(home, url, "update")
        say("damaged once: fetched again", s[-1:] == ["done"] and is_(home, new), s)
        for name in (bad, packed):
            if not any(n in name.replace("%20", " ") or v2["files"][n]["name"] in name for n in new if new[n] != old.get(n)):
                continue
            install(home, old, v1)
            GitHub.broken = {name: 99}
            s = run(home, url, "update")
            say(
                f"always damaged ({name.split('/')[1]}): given up, the old game is untouched",
                s[-1].startswith("fault") and is_(home, old),
                s,
            )
        GitHub.broken = {}

        install(home, old, v1)  # the power goes off while the files take their places: some are there, some not, the old list still stands
        stage = home / ".update"
        stage.mkdir()
        changed = [n for n in new if old.get(n) != new[n]]
        for n in changed[len(changed) // 2 :]:
            (stage / sha(new[n])).write_bytes(new[n])
        for n in changed[: len(changed) // 2]:
            (home / n).parent.mkdir(parents=True, exist_ok=True)
            (home / n).write_bytes(new[n])
        (stage / "apply.json").write_text(json.dumps(v2))
        s = run(home, "http://127.0.0.1:9/", "look")
        say(
            "a power cut in the middle is mended at the next start, even without internet", s[0].startswith("offline") and is_(home, new), s
        )

        install(home, old, v1)
        say(
            "without internet one can play the old one",
            run(home, "http://127.0.0.1:9/", "look")[0].startswith("offline") and is_(home, old),
        )

        install(home, new, {**v2, "time": 3000})
        say("a newer game is not offered an older one", run(home, url, "look")[0].startswith("current"))

        for evil in ("../outside.txt", "game/../../outside.txt", "/outside.txt", "C:/outside.txt", "game\\..\\..\\outside.txt"):
            v = json.loads(json.dumps(v2))
            v["files"][evil] = v["files"]["Windhalos.exe"]
            GitHub.files["/live/latest.json"] = json.dumps(v).encode()
            install(home, old, v1)
            s = run(home, url, "update")
            say(f"a list that wants to write to {evil} is refused", s[0].startswith("offline") and is_(home, old), s)

        if os.name == "nt":  # the program that runs replaces itself
            real = ENGINE.read_bytes()
            mine, next_ = {**old, "Windhalos.exe": real}, {**new, "Windhalos.exe": real + b"newer"}
            install(home, mine, offer(mine, "1" * 40, 1000))
            offer(next_, "2" * 40, 2000)
            s = run(home, url, "update", home / "Windhalos.exe")
            say("Windows: the running program is replaced", s[-1:] == ["done"] and is_(home, next_), s)
            s = run(home, url, "look", home / "Windhalos.exe")
            say(
                "Windows: the new program starts and clears the old one away",
                s[0].startswith("current") and not (home / "Windhalos.exe.old").exists(),
                s,
            )
    print("All good." if not faults else f"{faults} faults")
    sys.exit(1 if faults else 0)


main()
