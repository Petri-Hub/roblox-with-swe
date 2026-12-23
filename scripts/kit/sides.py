"""Who writes each type of a part, the game or the kit, and what may be left out.

Both need the whole part: the types live in one file and the functions that take
them in another.
"""

import re

import luautypes
from luautypes import NIL

_NAMED = re.compile(r"""\s*(?:\w+\.)?(\w+)\s*(?:<(.*)>)?\s*$""", re.S)
_WORDS = re.compile(r""""[^"]*"|'[^']*'|([A-Za-z_][\w.]*)""")


def environment(surfaces):
    """{name: type text} for every type of the part, aliases of itself left out."""
    found = {}
    for surface in surfaces:
        for name, text in [*surface.get("local", {}).items(), *surface["types"].items()]:
            if not re.match(rf"\w+\.{name}\b", text):  # `type Maybe<T> = Types.Maybe<T>`
                found[name] = text
    return found


def can_be_nil(node, env, seen=()):
    """Whether it may be left out, also through an alias such as `Maybe<T>`."""
    if node == NIL:
        return True
    if node[0] == "union":
        return any(can_be_nil(member, env, seen) for member in node[1])
    named = _NAMED.match(node[1]) if node[0] == "plain" else None
    if not named or named.group(1) in seen or named.group(1) not in env:
        return False
    name = named.group(1)
    return can_be_nil(luautypes.read(env[name]), env, (*seen, name))


def _names(node):
    return {word.split(".")[-1] for word in _WORDS.findall(luautypes.show(node)) if word}


def _arguments(text):
    reader = luautypes.Reader(text)
    while reader.peek():
        yield luautypes.parse(reader)
        if not reader.take(","):
            break


class _Walk:
    """Follow every type from the functions that use it, switching side at parameters."""

    def __init__(self, env, results=frozenset()):
        self.env, self.results = env, results
        self.seen, self.returned = set(), set()
        self.later = []  # names the game reads, followed once the written ones are known
        self.received, self.finishing = set(), False  # names a game's callback is handed

    def node(self, node, is_input):
        kind = node[0]
        if kind == "plain":
            self.plain(node[1], is_input)
        elif kind in ("union", "tuple"):
            for member in node[1]:
                self.node(member, is_input)
        elif kind == "record":
            for member in node[1].values():
                self.node(member, is_input)
        elif kind == "function":
            for _, parameter in node[1]:
                if is_input:
                    self.received.update(_names(parameter))
                self.node(parameter, not is_input)
            if not is_input:
                self.returned.update(_names(node[2]))
            self.node(node[2], is_input)

    def plain(self, text, is_input):
        named = _NAMED.match(text)
        if named and named.group(2):
            # the argument of a callback alias, such as `Handler<Button>`, is received
            flips = "->" in self.env.get(named.group(1), "")
            for argument in _arguments(named.group(2)):
                self.node(argument, is_input != flips)
        for word in _WORDS.finditer(text):
            if word.group(1):
                self.name(word.group(1).split(".")[-1], is_input)
                if named and named.group(2):
                    break  # only the alias itself; its arguments are done above

    def name(self, name, is_input):
        if name not in self.env:
            return
        # what a callback is handed, such as tokens, stays read even if the kit hands it on
        if not is_input or name in self.results or (self.finishing and name in self.received):
            self.later.append(name)
        elif (name, True) not in self.seen:
            self.seen.add((name, True))
            self.node(luautypes.read(self.env[name]), True)

    def finish(self):
        """What the game both writes and reads, such as a style, counts as written."""
        self.finishing = True
        while self.later:
            name = self.later.pop(0)
            if (name, True) not in self.seen and (name, False) not in self.seen:
                self.seen.add((name, False))
                self.node(luautypes.read(self.env[name]), False)


def inputs(surfaces):
    """The names of the types a game writes."""
    env = environment(surfaces)
    signatures = [luautypes.read(s) for surface in surfaces for s in surface["members"].values() if s]
    mentioned = set().union(*map(_names, signatures), *(_names(luautypes.read(t)) for t in env.values()))

    def walk(results):
        found = _Walk(env, results)
        for signature in signatures:
            found.node(signature, False)
        # such as each file's `Makers`, which nothing refers to and `env` keeps only one of
        for surface in surfaces:
            for name, text in surface["types"].items():
                if name not in mentioned:
                    found.node(luautypes.read(text), False)
        found.finish()
        return found

    # what a function hands back, such as a button, is read by the game, not written
    handles = frozenset(walk(frozenset()).returned)
    return {name for name, is_input in walk(handles).seen if is_input}
