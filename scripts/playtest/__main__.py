"""Play the game in Roblox Studio and report what happened.

run NAME...  build the place and play playtests/NAME.play, one after another in one turn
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

from clock import Clock
import luau
import output
import play
import report
import session
import steps
import studio
import targets
import team

ROOT = Path(__file__).resolve().parents[2]
PLAY_SECONDS = 190
TURN_SECONDS = 150  # after this long, a run of several plays lets the others in before the next one
CLEANUP_SECONDS = 45  # together, Studio is free again within 4 minutes


class OutOfTime(Exception):
    pass


def main(argv):
    parser = argparse.ArgumentParser(prog="playtest", description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("command", choices=("run", "check"))
    parser.add_argument("names", nargs="*", metavar="NAME", help="playtests/NAME.play")
    args = parser.parse_args(argv)
    if args.command == "check":
        return check([ROOT / "playtests" / f"{name}.play" for name in args.names] or
                     sorted((ROOT / "playtests").glob("*.play")))
    return run(args.names or ["smoke"])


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


def run(names):
    plays = []
    for name in names:
        if not re.fullmatch(r"[\w-]+", name):
            return stop(f"`{name}` isn't a play name. Use PLAY=loot for playtests/loot.play")
        try:
            plan = load(ROOT / "playtests" / f"{name}.play")
        except play.PlayError as error:
            return stop("\n".join(f"playtests/{name}.play {p}" for p in error.problems))
        folder = ROOT / "dist" / "playtest" / name
        folder.mkdir(parents=True, exist_ok=True)
        plays.append((name, plan, folder))
    for signal_number in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(signal_number, signal.default_int_handler)
    signal.signal(signal.SIGALRM, _out_of_time)
    clock, ran = Clock(), Ran(len(plays))
    try:
        while plays:
            label = " ".join(name for name, _, _ in plays)
            with session.lock(f"{label} in {ROOT}"):
                clock.lap("wait")
                play_turn(plays, clock, ran)
    except FileNotFoundError as error:
        return stop(f"`{error.filename}` isn't installed. Run `rokit install` in the project")
    except studio.StudioError as error:
        return stop(str(error))
    except KeyboardInterrupt:
        return stop("interrupted")
    print(clock.line())
    if len(names) > 1:
        print(f"playtest: {len(names)} plays, " + (f"failed: {' '.join(ran.failed)}" if ran.failed else "all ok"))
    return 1 if ran.failed else 0


class Ran:
    """What holds for the whole run, across its turns."""

    def __init__(self, total):
        self.total = total
        self.failed = []
        self.restarted = False  # Studio is killed and started again once per run at most


def play_turn(plays, clock, ran):
    """One turn with Studio: build, then play from the front of `plays`, which loses the ones played."""
    folder = plays[0][2]
    built = folder / f".build-{os.getpid()}.rbxlx"
    mapping = folder / f".sourcemap-{os.getpid()}.json"
    place = folder / f"{session.PREFIX}{plays[0][0]}.rbxlx"
    turn = None
    began = time.monotonic()
    try:
        # Built inside the turn, so a long wait never leaves an old build to play.
        for command in (["build", "--output", built], ["sourcemap", "--output", mapping]):
            done = subprocess.run(["rojo", *command], cwd=ROOT, capture_output=True, text=True)
            if done.returncode:
                raise studio.StudioError(f"the build failed:\n{done.stderr.strip()[-1500:]}")
        files = output.sourcemap(mapping)
        clock.lap("build")
        while plays and (turn is None or time.monotonic() - began < TURN_SECONDS):
            name, plan, folder = plays[0]
            for old in folder.glob("*.jpg"):
                old.unlink()
            result, log = report.Result(), []
            signal.alarm(PLAY_SECONDS)
            try:
                if turn is None:
                    shutil.copyfile(built, place)
                    turn = session.Session(clock)
                    turn.connect()
                    clock.lap("connect")
                    turn.open(place, ROOT)
                    clock.lap("open")
                    check_syntax(turn, plays)
                try:
                    play_once(turn, plan, folder, files, result, log)
                except Exception:
                    turn.check_team()  # what failed may only be that the watchdog killed the test
                    raise
                turn.stop()
            except studio.StudioHang as error:
                close_quietly(turn)
                if ran.restarted or turn.foreign is not False:
                    why = "" if ran.restarted else " It isn't killed: it may hold a place playtest didn't open"
                    raise studio.StudioError(f"Studio hung: {error}.{why}\nIf nothing there needs saving: "
                                             f"flatpak kill {studio.APP}, then run again")
                print(f"Studio hung ({error}); restarting it once", flush=True)
                studio.kill()
                ran.restarted, turn = True, None
                continue
            except team.NoRoom as error:
                result.failures.append(str(error))
                close_quietly(turn)
                turn = None
            except OutOfTime:
                result.failures.append(f"the play passed {PLAY_SECONDS} s and was stopped. Split it in two")
                close_quietly(turn)
                turn = None  # nothing of this play reaches the next one
            finally:
                signal.alarm(0)
            plays.pop(0)
            finish(name, folder, result, log, ran)
    finally:
        signal.alarm(0)
        if turn:
            close_quietly(turn)  # does nothing when it was closed already
        built.unlink(missing_ok=True)
        mapping.unlink(missing_ok=True)


def finish(name, folder, result, log, ran):
    path = folder / "log.txt"
    path.write_text("\n".join([*log, *(f"FAIL {f}" for f in result.failures),
                               *(f"{k.upper()} x{n} {m}" for (k, m), n in result.problems.items())]) + "\n")
    result.shots = [s.relative_to(ROOT) for s in result.shots]
    if ran.total > 1:
        print(f"== {name}")
    print(report.render(result, path.relative_to(ROOT)), flush=True)
    if not result.ok:
        ran.failed.append(name)


def play_once(turn, plan, folder, files, result, log):
    turn.lua("Edit", luau.DESKTOP, seconds=10, repeatable=True)  # the simulated device survives between plays
    started = time.monotonic()
    runners = {1: steps.Runner(turn, folder)}
    result.values, result.shots = runners[1].values, runners[1].shots
    if play.two_players(plan):
        turn.team = team.Team(turn)
        turn.team.start(1 if any(s.verb == "join" for s in plan) else 2)
    else:
        turn.play()

    arrive(turn, result, 1)
    if turn.team and 2 in turn.team.ids:
        arrive(turn, result, 2)
    turn.clock.lap("start")
    try:
        shown = 0
        for step in plan:
            began = time.monotonic()
            player = step.args.get("player", 1)
            if player not in runners:  # each player has its own screen, device and held keys
                runners[player] = steps.Runner(turn, folder)
                runners[player].values, runners[player].shots = result.values, result.shots
            try:
                if step.verb == "join":
                    turn.team.join()
                    arrive(turn, result, 2)
                else:
                    runners[player].run(step)
                log.append(f"ok   line {step.line} {step.verb} {step.text} ({time.monotonic() - began:.1f} s)")
            except steps.StepFailed as error:
                result.failures.append(f"line {step.line} {named(step)}: {error}")
                log.append(f"FAIL line {step.line} {step.verb} {step.text}")
            turn.check_team()
            log += [f"line {line} {side} returned: {text}" for line, side, text in result.values[shown:]]
            shown = len(result.values)
        for runner in runners.values():
            if runner.held and not turn.team:  # a key left down would still be down in the next play
                runner.run(play.Step(0, "release", ""))
        turn.clock.lap("steps")
        observe(turn, result, log, files)
        turn.clock.lap("report")
    except OutOfTime:
        observe(turn, result, log, files)  # what the game printed usually says why it was slow
        raise
    result.numbers += f", play {time.monotonic() - started:.0f} s"


def named(step):
    """The step as the file says it: `key2`, `expect client2`."""
    second = "2" if step.args.get("player") == 2 else ""
    return f"expect client{second}" if step.verb == "expect" and second else step.verb + second


def arrive(turn, result, player):
    """Waits for that player's character, and starts watching the prompts it is shown."""
    turn.player = player
    end = time.monotonic() + 20
    while turn.lua("Client", luau.CHARACTER_READY, repeatable=True) != "true":
        if time.monotonic() > end:
            result.failures.append(f"the character of player {player} didn't load within 20 s")
            break
        time.sleep(0.5)
    turn.lua("Client", targets.WATCH, repeatable=True)


def check_syntax(turn, plays):
    """Every play's code, before the first one is played."""
    code = [(name, s) for name, plan, _ in plays for s in plan if s.verb in play.CODE_VERBS]
    if not code:
        return
    sources = [f"return {s.args['code']}" if s.verb == "expect" else s.args["code"] for _, s in code]
    found = turn.lua("Edit", luau.syntax(sources), repeatable=True)
    if found:
        lines = []
        for entry in found.splitlines():
            index, _, message = entry.partition("\t")
            name, step = code[int(index) - 1]
            lines.append(f"playtests/{name}.play {syntax_error(step, message)}")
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
    sides = [("Server", 1), ("Client", 1)] + ([("Client", 2)] if turn.team and 2 in turn.team.ids else [])
    for datamodel, player in sides:
        turn.player = player
        found = luau.decode_history(turn.lua(datamodel, luau.HISTORY))
        history += found
        log.append(f"--- {datamodel}{'2' if player == 2 else ''} output")
        log += [output.translate(message, files) for _, message in found]
    result.problems = output.problems(history, files)
    parts, lights = turn.lua("Server", luau.WORLD).split()
    turn.player = 1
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
