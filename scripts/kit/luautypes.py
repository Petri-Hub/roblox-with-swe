"""Parse Luau type annotations into trees that can be compared.

A node is ("plain", text), ("union", [nodes]), ("record", {field: node}),
("function", [(name, node)], result) or ("tuple", [nodes]). `T?` is a union with
nil. An array element or an indexer is the field "[]" or "[K]" of a record.
"""

import re

_TOKEN = re.compile(
    r"""\s*("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|->|\.\.\.|[A-Za-z_]\w*|\d[\w.]*|\S)""")
NIL = ("plain", "nil")


class Reader:
    """Tokens of `code` (comments already blanked) from `pos` on, one at a time."""

    def __init__(self, code, pos=0):
        self.code, self.pos = code, pos

    def peek(self):
        match = _TOKEN.match(self.code, self.pos)
        return match.group(1) if match else ""

    def next(self):
        match = _TOKEN.match(self.code, self.pos)
        if not match:
            return ""
        self.pos = match.end()
        return match.group(1)

    def take(self, token):
        if self.peek() != token:
            return False
        self.next()
        return True

    def skip_brackets(self):
        """Pass over `<...>` or `(...)`, and return the text of it."""
        start, depth = self.pos, 0
        while token := self.next():
            depth += token in ("<", "(", "{", "[")
            depth -= token in (">", ")", "}", "]")
            if depth == 0:
                break
        return self.code[start : self.pos].strip()


def parse(reader):
    reader.take("|")
    members = [_optional(reader)]
    while reader.take("|"):
        members.append(_optional(reader))
    node = union(members)
    while reader.take("&"):  # intersections are only compared as text
        node = ("plain", f"{show(node)} & {show(_optional(reader))}")
    return node


def union(members):
    flat = []
    for member in members:
        for node in member[1] if member[0] == "union" else [member]:
            if node not in flat:
                flat.append(node)
    return flat[0] if len(flat) == 1 else ("union", flat)


def _optional(reader):
    node = _primary(reader)
    while reader.take("?"):
        node = union([node, NIL])
    return node


def _primary(reader):
    token = reader.peek()
    if token == "{":
        return _record(reader)
    if token == "(":
        return _function(reader)
    if token == "<":
        reader.skip_brackets()
        return _function(reader)
    reader.next()
    if token == "...":
        return ("plain", "..." + show(parse(reader)))
    while reader.take("."):
        token += "." + reader.next()
    if token == "typeof" or reader.peek() == "<":
        token += reader.skip_brackets()
    return ("plain", token)


def parameters(reader):
    """[(name, node)] of a `(...)` list. A parameter without a type is "unknown"."""
    found = []
    reader.take("(")
    while reader.peek() not in (")", ""):
        before = reader.pos
        name = reader.next()
        if reader.take(":"):
            found.append((name, parse(reader)))
        elif name == "..." and reader.peek() in (")", ","):
            found.append((name, ("plain", "unknown")))
        else:
            reader.pos = before
            node = parse(reader)
            # `function f(a, b)`: a lone lower case word is a name, not a type
            bare = node[0] == "plain" and re.fullmatch(r"[a-z_]\w*", node[1]) and node[1] not in _BASIC
            found.append((node[1], ("plain", "unknown")) if bare else ("", node))
        reader.take(",")
    reader.take(")")
    return found


_BASIC = {"nil", "string", "number", "boolean", "any", "unknown", "never", "thread", "buffer"}


def _function(reader):
    params = parameters(reader)
    if reader.take("->"):
        return ("function", params, parse(reader))
    if len(params) == 1:  # parentheses around one type
        return params[0][1]
    return ("tuple", [node for _, node in params])


def _record(reader):
    fields = {}
    reader.take("{")
    while reader.peek() not in ("}", ""):
        before = reader.pos
        name = reader.next()
        if name in ("read", "write") and reader.peek() not in (":", ",", "}"):
            before, name = reader.pos, reader.next()
        if name == "[":
            key = show(parse(reader))
            reader.take("]")
            reader.take(":")
            fields[f"[{key}]"] = parse(reader)
        elif reader.take(":"):
            fields[name] = parse(reader)
        else:
            reader.pos = before
            fields["[]"] = parse(reader)
        if not reader.take(","):
            reader.take(";")
    reader.take("}")
    return ("record", fields)


def show(node):
    kind = node[0]
    if kind == "plain":
        return node[1]
    if kind == "union":
        rest = [m for m in node[1] if m != NIL]
        optional = "?" if len(rest) < len(node[1]) else ""
        text = " | ".join(show(m) for m in rest)
        wrap = optional and (len(rest) > 1 or rest[0][0] == "function")
        return f"({text}){optional}" if wrap else text + optional
    if kind == "record":
        fields = [show(v) if k == "[]" else f"{k}: {show(v)}" for k, v in node[1].items()]
        return "{ " + ", ".join(fields) + " }" if fields else "{}"
    if kind == "tuple":
        return "(" + ", ".join(map(show, node[1])) + ")"
    params = ", ".join(f"{n}: {show(t)}" if n else show(t) for n, t in node[1])
    return f"({params}) -> {show(node[2])}"


def read(text):
    return parse(Reader(text))
