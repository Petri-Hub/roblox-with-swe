"""What one play found, as a few lines an agent can act on."""

from dataclasses import dataclass, field

LIMIT = 30
WIDTH = 220


@dataclass
class Result:
    failures: list = field(default_factory=list)  # one sentence each
    problems: dict = field(default_factory=dict)  # (level, message) -> count
    values: list = field(default_factory=list)  # (line, side, text)
    shots: list = field(default_factory=list)  # paths relative to the project
    numbers: str = ""

    @property
    def errors(self):
        return sum(1 for level, _ in self.problems if level == "error")

    @property
    def ok(self):
        return not self.failures and not self.errors


def verdict(result):
    if result.ok:
        return "playtest: ok"
    parts = []
    for count, noun in ((len(result.failures), "failed step"), (result.errors, "error")):
        if count:
            parts.append(f"{count} {noun}{'s' if count > 1 else ''}")
    return "playtest: " + ", ".join(parts)


def render(result, log):
    """At most LIMIT lines: failures and errors first, the verdict always last."""
    findings = [line for f in result.failures for line in f"FAIL {f}".split("\n")]
    for wanted in ("error", "warning"):
        findings += [f"{wanted.upper()} x{n} {message}"
                     for (level, message), n in result.problems.items() if level == wanted]
    findings += [f"line {line} {side} returned: {text}" for line, side, text in result.values]
    tail = [f"shot: {path}" for path in result.shots[:8]]
    if len(result.shots) > 8:
        tail.append(f"shot: {len(result.shots) - 8} more beside these")
    if result.numbers:
        tail.append(result.numbers)
    tail += [f"full log: {log}", verdict(result)]
    room = LIMIT - len(tail)
    if len(findings) > room:
        findings = findings[: room - 1] + [f"... {len(findings) - room + 1} more in the log"]
    return "\n".join(_short(line) for line in findings + tail)


def _short(line):
    indent = line[: len(line) - len(line.lstrip())]
    line = indent + " ".join(line.split())
    return line if len(line) <= WIDTH else line[: WIDTH - 3] + "..."
