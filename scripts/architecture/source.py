"""One source file, read once, and the small questions the checks ask about it.

`code` has comments blanked; `plain` also has strings blanked. Offsets match the
original text, so a pattern is searched in `plain` and its value read from `code`.
"""

import re

import luau

_NAME = r"[A-Za-z_]\w*"
_DOTTED = re.compile(rf"{_NAME}(?:\s*\.\s*{_NAME})*\Z")
_PAIRS = {")": "(", "]": "["}


class Source:
    def __init__(self, rel, realm, text):
        spans = []
        self.rel, self.realm = rel, realm
        self.code = luau.scrub(text, keep_strings=True, spans=spans)
        self.plain = luau.scrub(text, keep_strings=False)
        # (start, end, value, is interpolated) for each string literal
        self.strings = [(a, b, *_value(text[a:b])) for a, b in spans]
        self.params = set()
        for match in re.finditer(r"\bfunction\b[^(\n]*(?:<[^>]*>)?\(([^)]*)\)", self.plain):
            self.params.update(re.findall(rf"(?:^|,)\s*({_NAME})", match.group(1)))
        for match in re.finditer(r"\bfor\s+([^=\n]+?)\s+in\b", self.plain):
            self.params.update(re.findall(_NAME, match.group(1)))

    def line(self, offset):
        return luau.line_of(self.plain, offset)

    def args(self, open_paren):
        """[(start, end)] of each argument of the call whose `(` is at `open_paren`."""
        depth, start, found, i = 0, open_paren + 1, [], open_paren
        while i < len(self.plain):
            char = self.plain[i]
            if char in "([{":
                depth += 1
            elif char in ")]}":
                depth -= 1
                if depth == 0:
                    break
            elif char == "," and depth == 1:
                found.append((start, i))
                start = i + 1
            i += 1
        found.append((start, i))
        return [(a, b) for a, b in found if self.code[a:b].strip()]

    def text(self, span):
        return self.code[span[0] : span[1]].strip()

    def receiver(self, end):
        """The expression that ends right before offset `end`, such as `a.b:C("d")`."""
        i = end
        while True:
            while i and self.plain[i - 1].isspace():
                i -= 1
            if i and self.plain[i - 1] in ")]":
                close = self.plain[i - 1]
                depth = 0
                while i:
                    i -= 1
                    depth += (self.plain[i] == close) - (self.plain[i] == _PAIRS[close])
                    if not depth:
                        break
                continue
            word = re.search(rf"{_NAME}\Z", self.plain[max(0, i - 80) : i])
            if not word:
                break
            i -= len(word.group(0))
            before = self.plain[:i].rstrip()
            if before.endswith((".", ":")) and not before.endswith(("..", "::")):
                i = len(before) - 1
                continue
            break
        return self.code[i:end].strip()

    def rest_of_statement(self, start):
        """The expression starting at `start`: to the end of line, or of its brackets."""
        depth, i = 0, start
        while i < len(self.plain):
            char = self.plain[i]
            depth += (char in "([{") - (char in ")]}")
            if depth < 0 or (char == "\n" and depth == 0 and self.code[start:i].strip()):
                break
            i += 1
        return self.code[start:i].strip()


def _value(literal):
    if literal[0] in "\"'`":
        return literal[1:-1], literal[0] == "`" and "{" in literal
    level = literal.index("[", 1) + 1
    return literal[level:-level], False


def literal(expr):
    """The value of `expr` when it is one plain string literal, else None."""
    match = re.fullmatch(r'"([^"\\\n]*)"|\'([^\'\\\n]*)\'|`([^`\\\n{]*)`', expr)
    return next(g for g in match.groups() if g is not None) if match else None


class Constants:
    """What a name in code stands for, when only one string was ever given to it."""

    def __init__(self, sources):
        self.fields = {}
        for source in sources:
            for name, value in _assigned(source):
                self.fields.setdefault(name, set()).add(value)

    def value(self, expr, source):
        """The string `expr` stands for, or None when it cannot be known for sure."""
        expr = re.sub(r"\s*::.*\Z", "", expr.strip())
        direct = literal(expr)
        if direct is not None:
            return direct
        if not _DOTTED.match(expr):
            return None
        parts = re.split(r"\s*\.\s*", expr)
        if len(parts) == 1:
            return None if expr in source.params else _local(expr, source)
        # `Protocol.FOLDER` is a constant; `item.name` is data that differs per item
        if not parts[0][0].isupper():
            return None
        found = self.fields.get(parts[-1], set())
        return next(iter(found)) if len(found) == 1 else None


def _local(name, source):
    """The string a local holds, when the file only ever gives it that one."""
    if not re.search(rf"\blocal\s+{name}\b", source.plain):
        return None
    given = [value for found, value in _assigned(source) if found == name]
    assignments = re.findall(rf"(?<![\w.]){name}[ \t]*(?::[ \t]*string[ \t]*)?=(?!=)", source.plain)
    return given[0] if len(set(given)) == 1 and len(given) == len(assignments) else None


def _assigned(source):
    """(name, value) for every `name = "value"`, local, field or table entry."""
    pattern = rf"(?<![\w])({_NAME})[ \t]*(?::[ \t]*string[ \t]*)?=(?!=)[ \t]*(?=[\"'`])"
    starts = {a: value for a, _, value, mixed in source.strings if not mixed}
    for match in re.finditer(pattern, source.code):
        if match.end() in starts and source.plain[match.start(1)] != " ":
            yield match.group(1), starts[match.end()]
