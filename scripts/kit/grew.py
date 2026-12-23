"""Did a part only grow? Compare two surfaces of one file.

An input is a type the game writes, a result is one it reads. Growing means that
code written against the old surface still means the same.
"""

from typing import NamedTuple

import luautypes
from luautypes import NIL, show


class Break(NamedTuple):
    rule: str
    message: str


def _members_of(node):
    return node[1] if node[0] == "union" else [node]


def _quoted(nodes):
    return all(n[0] == "plain" and n[1][:1] in "\"'" for n in nodes)


def compare(where, old, new, is_input):
    """Yield a Break for each way `new` would break code that used `old`."""
    if old == new or show(old) == "unknown":
        return
    before, after = _members_of(old), _members_of(new)
    was_optional, is_optional = NIL in before, NIL in after
    before = [n for n in before if n != NIL]
    after = [n for n in after if n != NIL]
    if is_input and was_optional and not is_optional:
        yield Break("option-required", f"{where} was optional and is required")
    if not is_input and is_optional and not was_optional:
        yield Break("option-required", f"{where} could not be nil and now can")
    changed = Break("option-changed", f"{where} was {show(old)} and is {show(new)}")
    if len(before) == 1 and len(after) == 1 and before[0][0] == after[0][0] in ("record", "function"):
        walk = _record if before[0][0] == "record" else _function
        yield from walk(where, before[0], after[0], is_input)
        return
    removed = [n for n in before if n not in after]
    added = [n for n in after if n not in before]
    is_input = is_input or _quoted(before + after)
    if (removed and added) or (removed if is_input else added):
        yield changed


def _record(where, old, new, is_input):
    for name, node in old[1].items():
        if name not in new[1]:
            yield Break("option-removed", f"{where}.{name} is gone")
        else:
            yield from compare(f"{where}.{name}", node, new[1][name], is_input)
    for name, node in new[1].items():
        if is_input and name not in old[1] and NIL not in _members_of(node):
            yield Break("option-required", f"{where}.{name} is new and required")


def _function(where, old, new, is_input):
    before, after = old[1], new[1]
    if len(after) < len(before):
        yield Break("option-removed", f"{where} lost a parameter")
    for (name, was), (_, now) in zip(before, after):
        # what a result's function receives is written by the game, and the reverse
        yield from compare(f"{where}({name or '...'})", was, now, not is_input)
    for name, node in after[len(before) :]:
        # a function the game writes may ignore what it is given; one it calls may not
        if not is_input and NIL not in _members_of(node):
            yield Break("option-required", f"{where} has a new required parameter {name}".rstrip())
    if show(old[2]) != "()":
        yield from compare(f"{where} result", old[2], new[2], is_input)


def _names(node, found):
    """Every type name written inside `node`."""
    if node[0] == "plain":
        found.add(node[1])
    elif node[0] in ("union", "tuple"):
        for member in node[1]:
            _names(member, found)
    elif node[0] == "record":
        for member in node[1].values():
            _names(member, found)


def _inputs(surface):
    """The exported types a game writes: parameters of members, and what is inside them."""
    types = {name: luautypes.read(text) for name, text in surface["types"].items()}
    pending = set()
    for signature in surface["members"].values():
        if signature:
            for _, node in luautypes.read(signature)[1]:
                _names(node, pending)
    inputs = set()
    while pending:
        name = pending.pop()
        if name in types and name not in inputs:
            inputs.add(name)
            _names(types[name], pending)
    return inputs


def breaks(old, new):
    """Every Break between two surfaces of the same file."""
    inputs = _inputs(old)
    for name, text in old["types"].items():
        if name not in new["types"]:
            yield Break("option-removed", f"type {name} is gone")
            continue
        node = luautypes.read(text)
        is_input = name in inputs or (node[0] == "union" and _quoted(node[1]))
        yield from compare(name, node, luautypes.read(new["types"][name]), is_input)
    for name, signature in old["members"].items():
        if name not in new["members"]:
            yield Break("member-removed", f"{name} is gone")
        elif signature and new["members"][name]:
            now = luautypes.read(new["members"][name])
            yield from compare(name, luautypes.read(signature), now, False)
    yield from _defaults(old, new)


def _fields(surface):
    """Every option name of every exported record type."""
    found = set()
    for text in surface["types"].values():
        node = luautypes.read(text)
        if node[0] == "record":
            found.update(node[1])
    return found


def _defaults(old, new):
    for name, value in old["defaults"].items():
        now = new["defaults"].get(name)
        # a removed option is reported as that, not as a vanished default too
        if now != value and not (now is None and name in _fields(old) - _fields(new)):
            yield Break("default-changed", f"the default of {name} was {value} and is {now or 'gone'}")
    for name, value in new["defaults"].items():
        if name not in old["defaults"] and name in _fields(old):
            yield Break("default-changed", f"{name} had no default and now is {value}")


def growth(old, new):
    """What the file offers now that it did not before, in a few words."""
    before = _fields(old)
    notes = [f"new option {name}" for name in sorted(_fields(new) - before)]
    notes += [f"new {name}" for name in sorted(set(new["members"]) - set(old["members"]))]
    notes += [f"new type {name}" for name in sorted(set(new["types"]) - set(old["types"]))]
    return ", ".join(notes)
