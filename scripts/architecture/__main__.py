"""Check the project's architecture.

check           report every architecture violation
check --final   also the rules that half-built work breaks, and list the exceptions
rules           list every rule in force, the game's own included

Exit codes: 0 fine, 1 the game has a problem, 2 the tool or its configuration failed.
"""

import argparse
import sys
import tomllib
import traceback
from pathlib import Path

import checks
import report
import rules


def check(root, config, final):
    result = checks.run(root, config, final)
    print(*report.lines(result.found, result.allowed, final), sep="\n")
    return 1 if result.found else 0


def main(argv):
    parser = argparse.ArgumentParser(prog="architecture", description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("check", "rules"))
    parser.add_argument("--final", action="store_true", help="run the final rules too")
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2],
                        help="project root (default: the project this script lives in)")
    args = parser.parse_args(argv)
    root = args.root.resolve()
    try:
        config = tomllib.loads((root / "architecture.toml").read_text())
        if args.command == "rules":
            print(*rules.listing(root, config), sep="\n")
            return 0
        return check(root, config, args.final)
    except (OSError, tomllib.TOMLDecodeError, rules.ConfigError) as error:
        print(f"architecture: {error}")  # the configuration, not a crash
    except Exception:
        traceback.print_exc()
        print("architecture: the tool failed, not your code")
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
