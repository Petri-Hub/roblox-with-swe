"""`make check`: run the everyday checks and print only what needs fixing.

A step that passes prints nothing. A failing one prints its name and its output.
Every step runs even when one fails, so one round shows everything. JOBS=1 runs
them in turn instead of at once.
"""

import os
import re
import subprocess
import sys
import time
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


def make(target):
    return ["make", "-s", "--no-print-directory", target]


CHECK = (
    Step("lint", make("lint")),
    Step("types", make("typecheck"), fails_on="DeprecatedApi"),
    Step("architecture", make("check-architecture")),
    Step("specs", make("test")),
)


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
    return passed, [line for line in done.stdout.splitlines() if not _NOISE.match(line)]


def run(label, steps, root, jobs):
    """Run every step, print the failures and the verdict, return the exit code."""
    started = time.monotonic()
    failed = []
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        for step, (passed, lines) in zip(steps, pool.map(lambda s: run_step(s, root), steps)):
            if not passed:
                failed.append(step.name)
                print(f"--- {step.name} failed", *cut(lines), sep="\n")
    if failed:
        print(f"{label}: failed: {', '.join(failed)}")
        return 1
    names = ", ".join(step.name for step in steps)
    print(f"{label}: ok ({names}) {time.monotonic() - started:.1f} s")
    return 0


def main(root, steps=CHECK):
    if not (root / "Packages").exists():
        # never installed from here: two installs at once break each other
        print("check: run `make packages` first")
        return 1
    return run("check", steps, root, int(os.environ.get("JOBS") or len(steps)))


if __name__ == "__main__":
    sys.exit(main(Path(__file__).resolve().parents[1]))
