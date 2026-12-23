"""Read a .play file into steps, and name the line and the fix for anything wrong in it."""

import difflib
import re
import textwrap
from dataclasses import dataclass, field

VERBS = (
    "server", "client", "expect", "walk", "teleport", "use", "audit",
    "key", "hold", "release", "click", "hover", "shot", "device", "wait", "players", "join",
)
SHARED = ("server", "expect", "wait", "players", "join")  # the others act for one player: `use2` is the second
CODE_VERBS = ("server", "client", "expect")
SKIPPABLE = ("use", "click", "hover", "key", "hold")  # these take `unless client EXPR`
SIDES = ("server", "client")
NUMBER = r"-?\d+(?:\.\d+)?"
POINT = rf"({NUMBER})\s+({NUMBER})\s+({NUMBER})"
KEYS = tuple("ABCDEFGHIJKLMNOPQRSTUVWXYZ") + (
    "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine",
    "Space", "Return", "Escape", "Tab", "Backspace", "LeftShift", "RightShift", "LeftControl",
    "RightControl", "LeftAlt", "Up", "Down", "Left", "Right",
) + tuple(f"F{n}" for n in range(1, 13))


@dataclass
class Step:
    line: int
    verb: str
    text: str
    args: dict = field(default_factory=dict)


class PlayError(Exception):
    """A .play file that can't run. `problems` holds one "line N: what, and the fix" each."""

    def __init__(self, problems):
        super().__init__("\n".join(problems))
        self.problems = problems


def parse(source):
    steps, problems = [], []
    for line, head, block in _split(source, problems):
        verb, _, rest = head.partition(" ")
        try:
            steps.append(_step(line, verb, rest.strip(), block))
        except ValueError as error:
            problems.append(f"line {line}: {error}")
    if problems:
        raise PlayError(problems)
    if not steps:
        raise PlayError(["line 1: the file has no steps. Add one, for example: wait 1"])
    if problems := _players_problems(steps):
        raise PlayError(problems)
    return steps


def two_players(steps):
    return steps[0].verb == "players"


def _players_problems(steps):
    """`players 2` comes first, and nothing is asked of a second player who isn't there."""
    problems = [f"line {s.line}: `players 2` goes on the first line of the file" for s in steps[1:] if s.verb == "players"]
    joins = [s for s in steps if s.verb == "join"]
    problems += [f"line {s.line}: the second player can only `join` once" for s in joins[1:]]
    here = two_players(steps) and not joins
    for step in steps:
        if step.verb == "join":
            if not two_players(steps):
                problems.append(f"line {step.line}: `join` needs `players 2` on the first line of the file")
            here = True
        elif step.args.get("player") == 2 and not here:
            problems.append(f"line {step.line}: there is no second player " +
                            ("yet. Put this after `join`" if joins else "without `players 2` on the first line"))
    return problems


def _split(source, problems):
    """Group each unindented line with the indented lines under it."""
    found = []
    for number, raw in enumerate(source.splitlines(), 1):
        text = raw.rstrip()
        comment = text.lstrip().startswith("#")
        if text[:1] in (" ", "\t"):
            if found:
                found[-1][2].append("" if comment else text)
            elif not comment:
                problems.append(f"line {number}: indented, but there is no step above it. Remove the indent")
        elif found and (not text or comment):
            found[-1][2].append("")
        elif text and not comment:
            found.append((number, text, []))
    return found


def _step(line, verb, rest, block):
    if verb.endswith("2") and verb[:-1] in VERBS and verb[:-1] not in SHARED:
        step = _step(line, verb[:-1], rest, block)
        step.args["player"] = 2
        return step
    if verb == "record":
        raise ValueError("`record` isn't supported: Studio can't record video on Linux. Use a few `shot` steps")
    if verb not in VERBS:
        close = difflib.get_close_matches(verb.lower(), VERBS, 1)
        hint = f"Did you mean `{close[0]}`?" if close else f"Use one of: {', '.join(VERBS)}"
        raise ValueError(f"unknown step `{verb}`. {hint}")
    if verb in CODE_VERBS:
        return _code_step(line, verb, rest, block)
    if any(block):
        raise ValueError(f"`{verb}` takes one line. Remove the indented lines under it")
    rest = re.sub(r"\s+#(\s.*)?$", "", rest)  # `#list` is Luau, `# note` a comment
    unless = re.search(r"\s+unless client\s+(.+)$", rest) if verb in SKIPPABLE else None
    args = _ARGUMENTS[verb](rest[: unless.start()] if unless else rest)
    if unless:
        args["unless"] = unless.group(1)
    return Step(line, verb, rest, args)


def _code_step(line, verb, rest, block):
    args = {"side": verb}
    if verb == "expect":
        side, _, rest = rest.partition(" ")
        if side == "client2":
            side, args["player"] = "client", 2
        if side not in SIDES:
            raise ValueError("`expect` needs a side first: expect server EXPR, or expect client EXPR")
        args["side"] = side
        args["within"] = 5.0
    body = textwrap.dedent("\n".join(block)).rstrip()
    code = f"{rest}\n{body}" if body else rest
    args["code_line"] = line
    if not rest:
        code, args["code_line"] = body, line + 1
    if verb == "expect":
        within = re.search(rf"\s+within\s+({NUMBER})\s*$", code)
        if within:
            code, args["within"] = code[: within.start()], float(within.group(1))
            if not 0 < args["within"] <= 120:
                raise ValueError("`within` takes 1 to 120 seconds")
    if not code.strip():
        raise ValueError(f"`{verb}` needs Luau code, on the same line or indented under it")
    args["code"] = code
    return Step(line, verb, code.strip().splitlines()[0], args)


def _target(verb):
    def read(rest):
        if not rest:
            raise ValueError(f"`{verb}` needs a target: `{verb} workspace.Chest` or `{verb} tag:Exit`")
        if rest.startswith("tag:"):
            tag = re.fullmatch(r"tag:([\w-]+)(?:\[(\w+)=([^\]]*)\])?", rest)
            if not tag:
                raise ValueError(f"write `{verb} tag:Name` or `{verb} tag:Name[Attribute=Value]`")
            return {"tag": tag.group(1), "attribute": tag.group(2), "value": (tag.group(3) or "").strip("\"'")}
        point = re.fullmatch(POINT.replace(r"\s+", r"[\s,]+"), rest)
        if point and verb != "use":
            return {"point": [float(n) for n in point.groups()]}
        if point or re.match(r"-?\d", rest):
            raise ValueError("`use` takes an instance or a tag, not a position" if verb == "use"
                             else f"a position is three numbers: `{verb} 0 3 10`")
        return {"expression": rest}

    return read


def _audit(rest):
    if rest:
        raise ValueError("`audit` takes nothing after it")
    return {}


def _key(rest):
    match = re.fullmatch(rf"(\S+)(?:\s+for\s+({NUMBER}))?", rest)
    if not match:
        raise ValueError("write `key E`, or `key E for 2` to hold it 2 seconds")
    name, seconds = match.group(1), float(match.group(2) or 0)
    if name not in KEYS:
        close = next((k for k in KEYS if k.lower() == name.lower()), None)
        close = close or next(iter(difflib.get_close_matches(name, KEYS, 1)), None)
        raise ValueError(f"unknown key `{name}`. " + (f"Write `{close}`" if close else "Use names like E, Space, LeftShift"))
    if not 0 <= seconds <= 30:
        raise ValueError("a key can be held 30 seconds at most")
    return {"key": name, "seconds": seconds}


def _hold(rest):
    match = re.fullmatch(r"(\S+)\s+until client\s+(.+)", rest)
    if not match:
        raise ValueError("write `hold C|LeftControl until client EXPR`: the keys to try, and what shows it worked")
    keys = match.group(1).split("|")
    for key in keys:
        _key(key)
    return {"keys": keys, "until": match.group(2)}


def _release(rest):
    if rest:
        raise ValueError("`release` takes nothing after it")
    return {}


def _pointed(verb):
    def read(rest):
        if rest.startswith("client "):
            return {"expression": rest.removeprefix("client ")}
        if not rest:
            raise ValueError(f"`{verb}` needs a path: `{verb} Hud.Shop.Buy` (ScreenGui first)")
        path = re.sub(r"^(game\.)?(Players\.)?(LocalPlayer\.)?(PlayerGui\.|StarterGui\.)?", "", rest)
        return {"path": path.split(".")}

    return read


def _shot(rest):
    match = re.fullmatch(rf"([\w-]+)(?:\s+from\s+{POINT}\s+at\s+{POINT})?", rest)
    if not match:
        raise ValueError("write `shot NAME` or `shot NAME from x y z at x y z` (NAME: letters, digits, - and _)")
    numbers = [float(n) for n in match.groups()[1:] if n is not None]
    return {"name": match.group(1), "from": numbers[:3], "at": numbers[3:]}


def _players(rest):
    if rest != "2":
        raise ValueError("write `players 2`; a play has one player without it")
    return {}


def _join(rest):
    if rest:
        raise ValueError("`join` takes nothing after it")
    return {}


def _device(rest):
    if rest not in ("phone", "desktop"):
        raise ValueError("write `device phone` or `device desktop`")
    return {"device": rest}


def _wait(rest):
    if not re.fullmatch(NUMBER, rest) or not 0 <= float(rest) <= 60:
        raise ValueError("write `wait SECONDS`, 0 to 60, for example `wait 2`")
    return {"seconds": float(rest)}


_ARGUMENTS = {
    "walk": _target("walk"),
    "teleport": _target("teleport"),
    "use": _target("use"),
    "audit": _audit,
    "key": _key,
    "hold": _hold,
    "release": _release,
    "click": _pointed("click"),
    "hover": _pointed("hover"),
    "shot": _shot,
    "device": _device,
    "wait": _wait,
    "players": _players,
    "join": _join,
}
