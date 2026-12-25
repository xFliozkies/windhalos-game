"""Runs one script of land/ and writes down which files of the project it really read and wrote, so that play.py knows when it has to run again.
Nobody keeps a list of that by hand: a forgotten line in it would leave an old land behind. python tools/job.py ROOT NOTES SCRIPT [words]"""

import json, os, runpy, sys
from pathlib import Path

root, notes, script, *words = sys.argv[1:]
top = os.path.join(os.path.abspath(root), "")
reads, writes = set(), set()


def watch(event, args):
    if event != "open" or not isinstance(args[0], (str, bytes, os.PathLike)):
        return
    path = os.path.abspath(os.fsdecode(args[0]))
    if not path.startswith(top):
        return
    name = path[len(top) :].replace(os.sep, "/")
    if name.startswith(".local/") or "__pycache__" in name:
        return
    mode, flags = args[1], args[2] or 0
    if any(c in mode for c in "wax+") if mode else flags & (os.O_WRONLY | os.O_RDWR):
        writes.add(name)
    elif name not in writes:  # what it has just made itself is no source
        reads.add(name)


sys.addaudithook(watch)
sys.argv = [script, *words]
sys.path[0] = str(Path(script).parent)
runpy.run_path(script, run_name="__main__")
for module in [*sys.modules.values()]:  # Python may have taken a script out of its own cache
    file = getattr(module, "__file__", None)
    if file and os.path.abspath(file).startswith(top) and file.endswith(".py"):
        name = os.path.abspath(file)[len(top) :].replace(os.sep, "/")
        if name != "tools/job.py" and not name.startswith("."):
            reads.add(name)
reads.add(os.path.abspath(script)[len(top) :].replace(os.sep, "/"))
Path(notes).write_text(json.dumps({"reads": sorted(reads), "writes": sorted(writes)}), encoding="utf-8")
