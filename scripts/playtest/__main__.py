"""Play the game in Roblox Studio and report what happened.

run NAME   build the place and play playtests/NAME.play
check      validate every .play file, without Studio
"""

import argparse
import os
import re
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

import luau
import output
import play
import report
import session
import steps
import studio
import targets

ROOT = Path(__file__).resolve().parents[2]
PLAY_SECONDS = 190
CLEANUP_SECONDS = 45  # together, Studio is free again within 4 minutes


class OutOfTime(Exception):
    pass


def main(argv):
    parser = argparse.ArgumentParser(prog="playtest", description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("run", "check"))
    parser.add_argument("name", nargs="?", help="playtests/NAME.play")
    args = parser.parse_args(argv)
    if args.command == "check":
        return check([ROOT / "playtests" / f"{args.name}.play"] if args.name else
                     sorted((ROOT / "playtests").glob("*.play")))
    return run(args.name or "smoke")


def check(paths):
    bad = 0
    for path in paths:
        try:
            load(path)
        except play.PlayError as error:
            bad += 1
            for problem in error.problems:
                print(f"{path.relative_to(ROOT)} {problem}")
    print(f"playtest check: {bad} bad file(s)" if bad else f"playtest check: {len(paths)} file(s) ok")
    return 1 if bad else 0


def load(path):
    if not path.is_file():
        names = ", ".join(sorted(p.stem for p in path.parent.glob("*.play"))) or "none yet"
        raise play.PlayError([f"line 0: the file doesn't exist. Plays here: {names}"])
    return play.parse(path.read_text())


def run(name):
    if not re.fullmatch(r"[\w-]+", name):
        return stop(f"`{name}` isn't a play name. Use PLAY=loot for playtests/loot.play")
    try:
        plan = load(ROOT / "playtests" / f"{name}.play")
    except play.PlayError as error:
        return stop("\n".join(f"playtests/{name}.play {p}" for p in error.problems))
    folder = ROOT / "dist" / "playtest" / name
    folder.mkdir(parents=True, exist_ok=True)
    built = folder / f".build-{os.getpid()}.rbxlx"
    mapping = folder / f".sourcemap-{os.getpid()}.json"
    try:
        for command in (["build", "--output", built], ["sourcemap", "--output", mapping]):
            done = subprocess.run(["rojo", *command], cwd=ROOT, capture_output=True, text=True)
            if done.returncode:
                return stop(f"the build failed:\n{done.stderr.strip()[-1500:]}")
        files = output.sourcemap(mapping)
        for signal_number in (signal.SIGTERM, signal.SIGHUP):
            signal.signal(signal_number, signal.default_int_handler)
        with session.lock(f"{name} in {ROOT}"):
            return in_studio(name, plan, folder, built, files)
    except FileNotFoundError as error:
        return stop(f"`{error.filename}` isn't installed. Run `rokit install` in the project")
    except KeyboardInterrupt:
        return stop("interrupted")
    finally:
        built.unlink(missing_ok=True)
        mapping.unlink(missing_ok=True)


def in_studio(name, plan, folder, built, files):
    """Play once; if Studio hangs, restart it and try once more."""
    for old in folder.glob("*.jpg"):
        old.unlink()
    place = folder / f"{session.PREFIX}{name}.rbxlx"
    signal.signal(signal.SIGALRM, _out_of_time)
    signal.alarm(PLAY_SECONDS)
    restarted = False
    try:
        while True:
            shutil.copyfile(built, place)
            turn = session.Session()
            result, log = report.Result(), []
            try:
                play_once(turn, plan, place, folder, files, result, log)
                break
            except studio.StudioHang as error:
                close_quietly(turn)
                if restarted or turn.foreign is not False:
                    why = "" if restarted else " It isn't killed: it may hold a place playtest didn't open"
                    return stop(f"Studio hung: {error}.{why}\nIf nothing there needs saving: "
                                f"flatpak kill {studio.APP}, then run again")
                print(f"Studio hung ({error}); restarting it once", flush=True)
                studio.kill()
                restarted = True
            except OutOfTime:
                result.failures.append(f"the play passed {PLAY_SECONDS} s and was stopped. Split it in two")
                close_quietly(turn)
                break
            except BaseException:
                close_quietly(turn)
                raise
    except studio.StudioError as error:
        return stop(str(error))
    finally:
        signal.alarm(0)
    path = folder / "log.txt"
    path.write_text("\n".join([*log, *(f"FAIL {f}" for f in result.failures),
                               *(f"{k.upper()} x{n} {m}" for (k, m), n in result.problems.items())]) + "\n")
    result.shots = [s.relative_to(ROOT) for s in result.shots]
    print(report.render(result, path.relative_to(ROOT)))
    return 0 if result.ok else 1


def play_once(turn, plan, place, folder, files, result, log):
    turn.connect()
    turn.open(place, ROOT)
    check_syntax(turn, plan)
    turn.lua("Edit", luau.DESKTOP, seconds=10)  # the simulated device survives between runs
    started = time.monotonic()
    turn.play()
    runner = steps.Runner(turn, folder)
    result.values, result.shots = runner.values, runner.shots
    end = time.monotonic() + 20
    while turn.lua("Client", luau.CHARACTER_READY) != "true":
        if time.monotonic() > end:
            result.failures.append("the character didn't load within 20 s")
            break
        time.sleep(0.5)
    turn.lua("Client", targets.WATCH)
    try:
        shown = 0
        for step in plan:
            began = time.monotonic()
            try:
                runner.run(step)
                log.append(f"ok   line {step.line} {step.verb} {step.text} ({time.monotonic() - began:.1f} s)")
            except steps.StepFailed as error:
                result.failures.append(f"line {step.line} {step.verb}: {error}")
                log.append(f"FAIL line {step.line} {step.verb} {step.text}")
            log += [f"line {line} {side} returned: {text}" for line, side, text in runner.values[shown:]]
            shown = len(runner.values)
        observe(turn, result, log, files)
    except OutOfTime:
        observe(turn, result, log, files)  # what the game printed usually says why it was slow
        raise
    result.numbers += f", play {time.monotonic() - started:.0f} s"
    turn.close()


def check_syntax(turn, plan):
    code = [s for s in plan if s.verb in play.CODE_VERBS]
    if not code:
        return
    sources = [f"return {s.args['code']}" if s.verb == "expect" else s.args["code"] for s in code]
    found = turn.lua("Edit", luau.syntax(sources))
    if found:
        lines = []
        for entry in found.splitlines():
            index, _, message = entry.partition("\t")
            step = code[int(index) - 1]
            lines.append(syntax_error(step, message))
        raise studio.StudioError("\n".join(lines))


def syntax_error(step, message):
    """Studio counts lines in the wrapped chunk; turn that into the line of the .play file."""
    match = re.match(r'\[string ".*"\]:(\d+): (.*)', message, re.DOTALL)
    if not match:
        return f"line {step.line}: Luau syntax error: {message}"
    line, what = int(match.group(1)), match.group(2)
    last = step.args["code"].count("\n") + 1
    if line > last:  # it ran into the wrapper, so the code ends too early
        line, what = last, what.replace("got 'end'", "but the code ends there")
    return f"line {step.args['code_line'] + line - 1}: Luau syntax error: {what}"


def observe(turn, result, log, files):
    history = []
    for datamodel in ("Server", "Client"):
        found = luau.decode_history(turn.lua(datamodel, luau.HISTORY))
        history += found
        log.append(f"--- {datamodel} output")
        log += [output.translate(message, files) for _, message in found]
    result.problems = output.problems(history, files)
    parts, lights = turn.lua("Server", luau.WORLD).split()
    server = float(turn.lua("Server", luau.FRAME_TIME))
    client = float(turn.lua("Client", luau.FRAME_TIME))
    result.numbers = f"parts {parts}, lights {lights}, frame server {server:.1f} ms client {client:.1f} ms"


def close_quietly(turn):
    """Cleanup after a failure: its own errors must not hide the first one."""
    previous = signal.signal(signal.SIGINT, signal.SIG_IGN)
    signal.alarm(CLEANUP_SECONDS)
    try:
        turn.close()
    except (Exception, OutOfTime) as error:
        print(f"cleanup: {str(error) or 'Studio took too long'}. Check that Studio is on its start page")
    finally:
        signal.alarm(0)
        signal.signal(signal.SIGINT, previous)


def stop(message):
    print(message)
    print("playtest: didn't run" if message != "interrupted" else "playtest: interrupted")
    return 1


def _out_of_time(*_):
    raise OutOfTime()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
