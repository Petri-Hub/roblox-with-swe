"""What a game can see of one part file: exported types, members and defaults."""

import re

import checker  # noqa: F401
import luau
import luautypes

_TYPE = re.compile(r"(?m)^[ \t]*(export[ \t]+)?type[ \t]+(\w+)(?=[ \t]*[<=])")
_DEFAULTED = re.compile(r"\b(?:options|props)\.(\w+)[ \t\n]+or\b(?![ \t\n]*(?:options|props)\.\w+[ \t\n]+then)")
_NOT_FALSE = re.compile(r"\b(?:options|props)\.(\w+)\s*~=\s*false\b")
_IF_NIL = re.compile(r"\bif\s+(?:options|props)\.(\w+)\s*==\s*nil\s+then\b(.*?)\belse\s+(?:options|props)\.\1\b", re.S)
_ENDS = re.compile(r"(?:then|do|and|or|else|elseif|end)\b")


def of(text):
    """{"types": {name: exported type}, "local": {name: type}, "members": {name: signature}, "defaults": {option: value}}."""
    code = luau.scrub(text, keep_strings=True)
    plain = luau.scrub(text, keep_strings=False)
    types, local = {}, {}
    for match in _TYPE.finditer(plain):
        reader = luautypes.Reader(code, match.end())
        if reader.peek() == "<":
            reader.skip_brackets()
        reader.take("=")
        (types if match.group(1) else local)[match.group(2)] = luautypes.show(luautypes.parse(reader))
    return {"types": types, "local": local, "members": _members(code, plain), "defaults": _defaults(code, plain)}


def _signature(code, pos):
    """The type of the function whose parameter list starts at `pos`."""
    reader = luautypes.Reader(code, pos)
    if reader.peek() == "<":
        reader.skip_brackets()
    params = luautypes.parameters(reader)
    result = luautypes.parse(reader) if reader.take(":") else ("plain", "unknown")
    return luautypes.show(("function", params, result))


def _members(code, plain):
    members = {}
    if match := re.search(r"(?m)^return[ \t]+function\b", plain):
        members["call"] = _signature(code, match.end())
    if match := re.search(r"(?m)^return[ \t]*(?=\{)", plain):
        members.update(dict.fromkeys(_keys(plain, match.end()), ""))
    returned = re.findall(r"(?m)^return[ \t]+([A-Za-z_]\w*)[ \t]*$", plain)
    if not returned:
        return members
    name = returned[-1]
    if match := re.search(rf"(?m)^local[ \t]+{name}\b[^=\n]*=[ \t]*(?=\{{)", plain):
        members.update(dict.fromkeys(_keys(plain, match.end()), ""))
    for match in re.finditer(rf"(?m)^{name}\.(\w+)[ \t]*(?::[^=\n]+)?=(?!=)", plain):
        members[match.group(1)] = ""
    for match in re.finditer(rf"\bfunction[ \t]+{name}[.:](\w+)", plain):
        members[match.group(1)] = _signature(code, match.end())
    return members


def _keys(plain, brace):
    """The names given in the table that opens at `brace`, not in tables inside it."""
    depth, i, keys = 0, brace, []
    while i < len(plain):
        char = plain[i]
        depth += (char in "([{") - (char in ")]}")
        if depth == 0:
            break
        if depth == 1 and char in "{,;":
            if key := re.compile(r"\s*([A-Za-z_]\w*)\s*=(?!=)").match(plain, i + 1):
                keys.append(key.group(1))
        i += 1
    return keys


def _value(code, plain, start):
    """The expression that starts at `start`, without spaces."""
    start = len(code) - len(code[start:].lstrip())  # a string is blank in `plain`
    depth, i = 0, start
    while i < len(plain):
        char = plain[i]
        if depth == 0 and i > start:
            if char in ",)]}\n" or (not plain[i - 1].isalnum() and _ENDS.match(plain, i)):
                break
        depth += (char in "([{") - (char in ")]}")
        i += 1
    return re.sub(r"\s+", "", code[start:i])


def _defaults(code, plain):
    found = {}
    for match in _DEFAULTED.finditer(plain):
        found.setdefault(match.group(1), set()).add(_value(code, plain, match.end()))
    for match in _NOT_FALSE.finditer(plain):
        found.setdefault(match.group(1), set()).add("true")
    for match in _IF_NIL.finditer(plain):
        value = code[match.start(2) : match.end(2)]
        found.setdefault(match.group(1), set()).add(re.sub(r"\s+", "", value))
    return {name: " | ".join(sorted(values)) for name, values in sorted(found.items())}
