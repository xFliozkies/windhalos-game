"""The parts in C, for speed. Compiled with Zig's C compiler, which uv installs on every system, into .local/build.
Exact arithmetic and no special instructions of one processor: every computer has to build the same land."""

import ctypes, hashlib, os, platform, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BUILD = HERE.parent / ".local/build"


def compiled(name):
    src = HERE / f"{name}.c"
    lib = BUILD / f"{src.stem}-{hashlib.sha256(src.read_bytes()).hexdigest()[:16]}{'.dll' if platform.system() == 'Windows' else '.so'}"
    if not lib.exists():
        BUILD.mkdir(parents=True, exist_ok=True)
        part = lib.with_name(f"{os.getpid()}-{lib.name}")
        subprocess.run(
            [
                sys.executable,
                "-m",
                "ziglang",
                "cc",
                "-O3",
                "-march=x86_64",
                "-ffp-contract=off",
                "-shared",
                "-fPIC",
                "-o",
                str(part),
                str(src),
            ],
            check=True,
        )
        os.replace(part, lib)
    return ctypes.CDLL(str(lib))


if __name__ == "__main__":
    compiled("noise")
    compiled("mesh")
    compiled("red/sculpt")
