"""`make check` and `make finish`: run the checks and print only what needs fixing.

check   lint, types, architecture and specs, after each round of edits
finish  once, before calling the work done: also formatting (applied), the final
        architecture rules, check-kit, a build, and then every play

A step that passes prints nothing. A failing one prints its name and its output.
Every step runs even when one fails, so one round shows everything. JOBS=1 runs
them in turn instead of at once. PLAYS=none finishes without Studio.
"""

import hashlib
import os
import re
import subprocess
import sys
import time
import tomllib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import NamedTuple

MAX_LINES = 40
_NOISE = re.compile(r"make(\[\d+\])?: |\[INFO\] |\[WARN\] client does not allow |Created sourcemap ")


class Step(NamedTuple):
    name: str
    command: list
    # output that means failure even when the command exits 0
    fails_on: str | None = None
    # output worth reading even when the step passes
    shows: str | None = None


def make(target):
    return ["make", "-s", "--no-print-directory", target]


CHECK = (
    Step("lint", make("lint")),
    Step("types", make("typecheck"), fails_on="DeprecatedApi"),
    Step("architecture", make("check-architecture")),
    Step("specs", make("test")),
)

PYTHON = [sys.executable, "-B"]
FINISH = (
    CHECK[0],
    CHECK[1],
    # an exception is never silent: the final run lists each one
    Step("architecture", [*PYTHON, "scripts/architecture", "check", "--final"], shows=r"(?m)^allowed "),
    CHECK[3],
    Step("check-kit", make("check-kit"), shows="changed since"),
    Step("build", make("build")),
)
# a tool's own tests run only when the tool changed
TOOL_TESTS = {
    "test-architecture": ("scripts/architecture/",),
    "test-playtest": ("scripts/playtest/",),
    "test-kit": ("scripts/kit/", "scripts/check.py", "scripts/test_check.py"),
}


def cut(lines):
    """At most MAX_LINES: the first findings, and the end where the summary is."""
    if len(lines) <= MAX_LINES:
        return lines
    head, tail = MAX_LINES - 10, 9
    return [*lines[:head], f"... {len(lines) - head - tail} lines left out ...", *lines[-tail:]]


def run_step(step, root):
    """(passed, the lines worth reading)."""
    done = subprocess.run(step.command, cwd=root, text=True, errors="replace",
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    passed = done.returncode == 0 and not (step.fails_on and step.fails_on in done.stdout)
    lines = [line for line in done.stdout.splitlines() if not _NOISE.match(line)]
    if passed and not (step.shows is not None and re.search(step.shows, done.stdout)):
        lines = []
    return passed, lines


def run(steps, root, jobs):
    """Run every step, print what needs reading, return the names of the failed ones."""
    failed = []
    with ThreadPoolExecutor(max_workers=max(1, jobs)) as pool:
        for step, (passed, lines) in zip(steps, pool.map(lambda s: run_step(s, root), steps)):
            if not passed:
                failed.append(step.name)
                print(f"--- {step.name} failed", *cut(lines), sep="\n")
            elif lines:
                print(f"--- {step.name}", *cut(lines), sep="\n")
    return failed


def verdict(label, names, failed, started, unplayed=()):
    if failed:
        print(f"{label}: failed: {', '.join(failed)}")
        return 1
    if unplayed:
        print(f"{label}: ok, NOT PLAYED: {', '.join(unplayed)}")
    else:
        print(f"{label}: ok ({', '.join(names)}) {time.monotonic() - started:.1f} s")
    return 0


def check(root, steps=CHECK):
    started = time.monotonic()
    failed = run(steps, root, int(os.environ.get("JOBS") or len(steps)))
    return verdict("check", [s.name for s in steps], failed, started)


def _sources(root):
    return {path: hashlib.sha256(path.read_bytes()).digest()
            for folder in ("src", "tests") for path in (root / folder).rglob("*.lua*")}


def format_sources(root, step):
    """Apply the formatting and name the files it changed. False when it could not."""
    before = _sources(root)
    failed = run([step], root, 1)
    after = _sources(root)
    if changed := sorted(str(p.relative_to(root)) for p in after if after[p] != before.get(p)):
        print(f"formatted: {', '.join(changed)}")
    return not failed


def changed_files(root):
    """What differs from kit.lock. None, meaning "assume everything", when unknown."""
    done = subprocess.run([*PYTHON, "scripts/kit", "changed"], cwd=root, capture_output=True, text=True)
    return [line for line in done.stdout.splitlines() if line] if done.returncode == 0 else None


def plays(root, changed):
    """Every play, except those that only show a kit part nobody touched."""
    names = sorted(path.stem for path in (root / "playtests").glob("*.play"))
    kit = root / "kit.toml"
    if changed is None or not kit.exists():
        return names
    idle, touched = set(), set()
    for part in tomllib.loads(kit.read_text()).get("part", []):
        folders = tuple(f"src/{realm}/{part['name']}/" for realm in ("server", "client", "shared"))
        moved = any(rel.startswith(folders) for rel in changed)
        (touched if moved else idle).update(part.get("plays", []))
    return [name for name in names if name not in idle - touched]


def play_step(name):
    # shown even when it passes: it says which pictures to open
    return Step(f"play {name}", [*PYTHON, "scripts/playtest", "run", name], shows="")


def finish(root, steps=FINISH, formatter=Step("format", make("format-apply")), player=play_step):
    started = time.monotonic()
    formatted = format_sources(root, formatter)
    changed = changed_files(root)
    tests = [Step(name, make(name)) for name, folders in TOOL_TESTS.items()
             if changed is None or any(rel.startswith(folders) for rel in changed)]
    steps = [*steps, *tests]
    failed = run(steps, root, int(os.environ.get("JOBS") or len(steps)))
    failed = ([] if formatted else [formatter.name]) + failed
    names = [formatter.name, *(s.name for s in steps)]
    todo = plays(root, changed)
    if os.environ.get("PLAYS") == "none":
        return verdict("finish", names, failed, started, unplayed=todo)
    if failed:
        print(f"not played until the rest passes: {', '.join(todo)}")
    else:  # one by one: they share one Studio
        for step in map(player, todo):
            failed += run([step], root, 1)
            names.append(step.name)
    return verdict("finish", names, failed, started)


def main(root, command="check", **steps):
    if not (root / "Packages").exists():
        # never installed from here: two installs at once break each other
        print(f"{command}: run `make packages` first")
        return 1
    return {"check": check, "finish": finish}[command](root, **steps)


if __name__ == "__main__":
    sys.exit(main(Path(__file__).resolve().parents[1], *sys.argv[1:2]))
