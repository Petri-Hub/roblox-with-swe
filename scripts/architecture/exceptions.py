"""`-- architecture: allow RULE reason`: the one way to accept a finding.

On the line of the finding or alone on the line above. `max-lines` goes on line 1
with the file's own limit: `-- architecture: allow max-lines 420 reason`.
"""

import re
from typing import NamedTuple

from violation import Violation

# rules about what Roblox or Rojo cannot do, and about the exceptions themselves
REFUSED = {
    "client-never-requires-server", "server-never-requires-client", "shared-never-requires-realms",
    "require-unresolved", "require-not-a-module", "unmapped-file", "layout", "realm-entry",
    "script-never-starts", "limit-loosened", "allow-unused", "allow-refused",
}
# rules that only run with --final, so their exceptions are only judged then
FINAL = {"module-never-required", "remote-has-no-listener", "unknown-asset"}
_MARK = re.compile(r"--[ \t]*architecture:[ \t]*allow[ \t]+(\S+)[ \t]*(.*)")


class Allow(NamedTuple):
    path: str
    line: int
    rule: str
    limit: int | None
    reason: str
    alone: bool  # nothing else on its line, so it speaks about the next one


def parse(rel, text, code):
    """The exceptions written in one file. `code` is `text` with comments blanked."""
    offset = 0
    for number, line in enumerate(text.splitlines(keepends=True), 1):
        match = _MARK.search(line)
        # a mark inside a string is still there in `code`, so it is not a comment
        if match and code[offset + match.start()] != "-":
            rule, reason = match.group(1), match.group(2).strip()
            limit = None
            if rule == "max-lines" and (given := re.match(r"(\d+)\s*", reason)):
                limit, reason = int(given.group(1)), reason[given.end():]
            yield Allow(rel, number, rule, limit, reason, not line[: match.start()].strip())
        offset += len(line)


def _refusal(allow):
    if allow.rule in REFUSED:
        return f"`{allow.rule}` accepts no exceptions. Delete this line and fix the code."
    if len(allow.reason.split()) < 3:
        return "an exception needs a reason of at least three words, after the rule."
    if allow.rule == "max-lines" and (allow.limit is None or allow.line != 1):
        return "write it on line 1 with the file's own limit: `-- architecture: allow max-lines 420 reason`."
    return None


def _covers(allow, violation):
    if (allow.path, allow.rule) != (violation.path, violation.rule):
        return False
    if allow.rule == "max-lines":
        return True
    return violation.line == allow.line or (allow.alone and violation.line == allow.line + 1)


def apply(found, allows, sizes, final):
    """(the findings that remain, the exceptions that silenced one).

    `sizes` is the number of lines of each file, for `max-lines`.
    """
    remaining, good, matched, used = [], [], set(), set()
    for allow in allows:
        if message := _refusal(allow):
            remaining.append(Violation(allow.path, allow.line, "allow-refused", message))
        else:
            good.append(allow)
    for violation in found:
        allow = next((a for a in good if _covers(a, violation)), None)
        if allow is None:
            remaining.append(violation)
            continue
        matched.add(allow)
        if allow.rule == "max-lines" and sizes[allow.path] > allow.limit:
            message = f"{sizes[allow.path]} lines; the exception allows {allow.limit}. Split it by responsibility."
            remaining.append(violation._replace(message=message))
        else:
            used.add(allow)
    for allow in good:
        if allow not in matched and (final or allow.rule not in FINAL):
            remaining.append(Violation(allow.path, allow.line, "allow-unused",
                                       f"nothing here breaks `{allow.rule}`. Delete this exception."))
    return sorted(remaining), sorted(used)
