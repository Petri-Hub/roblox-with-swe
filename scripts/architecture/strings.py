"""Rules about what a string literal says."""

import re

# what may follow the name inside the braces: .field, :method(), (), [index]
_AFTER = r"(?:\.\w+|:\w+\([^{}]*\)|\([^{}]*\)|\[[^{}]*\])*"
_HOLE = re.compile(rf"\{{\s*#?([A-Za-z_]\w*){_AFTER}(?:\s*(?:[-+*/%]|\.\.|//)\s*[\w.]+)*\s*\}}")
_LIBRARIES = {"math", "string", "tostring", "os", "table"}
_SEARCHES = re.compile(r"\b(gsub|gmatch|match|find|split|replace)\s*\([^()]*$")


def _exists(name, source):
    if name in _LIBRARIES or name in source.params:
        return True
    return bool(re.search(rf"\blocal\s+(?:function\s+)?(?:[\w ,:?.]*[ ,])?{name}\b", source.plain))


def plain_string_braces(source):
    """Yield (line, message) for a quoted string that was meant to be interpolated."""
    for start, end, value, _ in source.strings:
        if source.code[start] not in "\"'" or _SEARCHES.search(source.plain[:start]):
            continue
        if any(_exists(hole.group(1), source) for hole in _HOLE.finditer(value)):
            shown = value if len(value) <= 40 else value[:40] + "..."
            yield source.line(start), f'"{shown}" prints the braces. Use backticks: `{shown}`.'
