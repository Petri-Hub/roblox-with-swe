"""Keep the kit's parts and tools able to move between games.

check    fail when a part no longer does what code written for kit.lock expects
changed  print the files that differ from kit.lock, one per line
lock     write kit.lock for the version in kit.toml (only in the kit's repository)

Exit codes: 0 fine, 1 the game has a problem, 2 the tool or its configuration failed.
"""

import argparse
import json
import subprocess
import sys
import tomllib
import traceback
from pathlib import Path

import compare
import lock



def _count(number, word):
    return f"{number} {word}{'' if number == 1 else 's'}"


def _patch_base(root):
    try:
        done = subprocess.run(["git", "log", "-1", "--format=%h", "--", lock.LOCK], cwd=root,
                              capture_output=True, text=True)
    except OSError:
        return ""
    return done.stdout.strip()


def check(root, kit, locked):
    if locked is None:
        print("check-kit: no kit.lock yet")
        return 0
    result = compare.run(root, kit, locked)
    for name in result.unused:
        print(f"{name}: not used here")
    if result.changed:
        print(f"changed since kit {locked['version']}, to send back to the kit:")
        width = max(map(len, result.changed))
        for rel, note in result.changed.items():
            print(f"  {rel:{width}}   {note}".rstrip())
        if base := _patch_base(root):
            print(f"  patch: git diff {base} -- {' '.join(result.changed)}")
    if result.problems:
        print(*result.problems, sep="\n")
    verdict = _count(len(result.problems), "problem") if result.problems else "ok"
    files = f", {_count(len(result.changed), 'file')} changed" if result.changed else ""
    print(f"check-kit: {verdict}{files}")
    return 1 if result.problems else 0


def write(root, kit, locked):
    project = lock.Project(root, kit)
    broke = [f"{rel}:{line}: [part-requires-game] requires {target}" for rel, line, target in project.outside()]
    if broke:
        print(*broke, sep="\n")
        print("kit lock: refused, a part depends on the game")
        return 1
    if locked is not None:
        problems = compare.run(root, kit, locked).problems
        if not lock.newer(kit["version"], locked["version"], bool(problems)):
            print(*problems, sep="\n", end="\n" if problems else "")
            need = "a larger major number (minor while the major is 0)" if problems else "a new version"
            print(f"kit lock: refused, {kit['version']} after {locked['version']}: set {need} in kit.toml")
            return 1
    (root / lock.LOCK).write_text(json.dumps(lock.build(project), indent=1, sort_keys=True) + "\n")
    print(f"kit lock: wrote {lock.LOCK} for {kit['version']}")
    return 0


def main(argv):
    parser = argparse.ArgumentParser(prog="kit", description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("check", "changed", "lock"))
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2],
                        help="project root (default: the project this script lives in)")
    args = parser.parse_args(argv)
    root = args.root.resolve()
    try:
        kit, locked = lock.manifest(root), lock.read_lock(root)
        if args.command == "check":
            return check(root, kit, locked)
        if args.command == "lock":
            return write(root, kit, locked)
        if locked is not None:
            print(*compare.run(root, kit, locked).changed, sep="\n")
        else:  # nothing to compare with, so everything counts as changed
            project = lock.Project(root, kit)
            print(*lock.tool_files(root, kit), *(r for files in project.files.values() for r in files), sep="\n")
        return 0
    except (OSError, tomllib.TOMLDecodeError, lock.ConfigError) as error:
        print(f"kit: {error}")
    except Exception:
        traceback.print_exc()
        print("kit: the tool failed, not your code")
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
