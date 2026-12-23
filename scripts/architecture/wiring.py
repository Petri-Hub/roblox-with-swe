"""Code that passes every other check and still does nothing in the game.

A remote with nobody on the other end, a module nobody loads, a Script nobody
starts. These rules stay silent whenever the answer could be yes: a missed bug is
cheaper than a false alarm.
"""

import re
import tomllib

import forbid
import rojo
from source import Constants

# what one side does -> (the side that does it, what the other side must do)
_SENDS = {
    "FireServer": ("client", "OnServerEvent"),
    "FireClient": ("server", "OnClientEvent"),
    "FireAllClients": ("server", "OnClientEvent"),
    "InvokeServer": ("client", "OnServerInvoke"),
    "InvokeClient": ("server", "OnClientInvoke"),
}
_HANDLERS = {
    "OnServerEvent": "server",
    "OnClientEvent": "client",
    "OnServerInvoke": "server",
    "OnClientInvoke": "client",
}
_MEMBER = re.compile(rf":\s*({'|'.join(_SENDS)})\b|\.\s*({'|'.join(_HANDLERS)})\b")
# `Folder.Name:FireServer()` names a remote when the folder's name contains one of these
_REMOTE_FOLDER = re.compile("Remote|Event|Network|Net", re.I)


class _Remotes:
    """Which remote, by instance name, a `x:FireServer()` or `x.OnServerEvent` means."""

    def __init__(self, constants):
        self.constants = constants

    def name(self, expr, source, seen=()):
        expr = re.sub(r"\s*::.*\Z", "", expr.strip(), flags=re.S)
        if expr.startswith("(") and expr.endswith(")"):
            return self.name(expr[1:-1], source, seen)
        if re.fullmatch(r"[A-Za-z_]\w*", expr):
            return self._variable(expr, source, seen)
        call = re.search(r"([.:]?)\s*([A-Za-z_]\w*)\s*\(([^()]*)\)\Z", expr)
        if call:
            method, function, args = call.group(1) == ":", call.group(2), call.group(3)
            if function in ("WaitForChild", "FindFirstChild"):
                return self.constants.value(args.split(",")[0], source)
            # a project's own helper, such as Remotes.event("Throw")
            if method or function in ("require", "GetService", "new"):
                return None
            return self.constants.value(args, source)
        member = re.fullmatch(r"(.+)\.\s*([A-Za-z_]\w*)", expr, re.S)
        if member and _REMOTE_FOLDER.search(member.group(1).split(".")[-1]):
            return member.group(2)
        return None

    def _variable(self, name, source, seen):
        if name in source.params or name in seen:
            return None
        names = set()
        pattern = rf"(?<![\w.:]){name}[ \t]*(?::[ \t]*[\w.?]+[ \t]*)?=(?!=)"
        for match in re.finditer(pattern, source.plain):
            rhs = source.rest_of_statement(match.end())
            if rhs in ("nil", "") or rhs.startswith("{"):
                continue
            if re.match(r"Instance\s*\.\s*new\b", rhs):
                given = re.search(rf"(?<![\w.]){name}\.Name[ \t]*=(?!=)", source.plain)
                names.add(self.constants.value(source.rest_of_statement(given.end()), source) if given else None)
            else:
                names.add(self.name(rhs, source, (*seen, name)))
        return names.pop() if len(names) == 1 else None


def unheard_remotes(sources):
    remotes = _Remotes(Constants(sources))
    sends, handlers = [], []  # (source, line, member, remote name or None)
    for source in sources:
        for match in _MEMBER.finditer(source.plain):
            member = match.group(1) or match.group(2)
            name = remotes.name(source.receiver(match.start()), source)
            (sends if member in _SENDS else handlers).append((source, source.line(match.start()), member, name))

    heard = {(member, name) for _, _, member, name in handlers}
    sent = {(_SENDS[member][1], name) for _, _, member, name in sends}
    for source, line, member, name in sends:
        side, needed = _SENDS[member]
        if name is None or source.realm != side or (needed, name) in heard or (needed, None) in heard:
            continue
        yield source.rel, line, "remote-has-no-listener", (
            f"{member} on `{name}`, but the {_HANDLERS[needed]} never connects {needed} for it. "
            "Add the handler there, or use the same remote name on both sides."
        )
    for source, line, member, name in handlers:
        if name is None or source.realm != _HANDLERS[member] or (member, name) in sent or (member, None) in sent:
            continue
        senders = " or ".join(verb for verb, (_, needed) in _SENDS.items() if needed == member)
        yield source.rel, line, "remote-has-no-listener", (
            f"{member} listens on `{name}`, but nothing calls {senders} on it, so this never runs. "
            "Fire it from the other side, fix the name, or delete the handler."
        )

# a bare number given to one of these is an asset ID
_ASSET_PROPERTIES = "SoundId|Image|Texture|TextureID|TextureId|MeshId|AnimationId"
_ASSETS = (
    r"rbxassetid://(\d+)",
    r"rbxassetid://[\"'][ \t]*\.\.[ \t]*(\d+)",
    rf"\b(?:{_ASSET_PROPERTIES})\b[\"']?[ \t]*[=:][ \t]*[\"']?(\d{{5,}})\b",
)


def never_started(sources, realms):
    bootstraps = {f"{realms[realm]}/{name}" for realm, name in rojo.BOOTSTRAP.items()}
    for source in sources:
        if source.rel.endswith((".server.luau", ".client.luau", ".server.lua", ".client.lua")) and source.rel not in bootstraps:
            yield source.rel, 1, "script-never-starts", (
                "a Script here is not started. Rename it to a ModuleScript and start the feature from its "
                "<realm>/<family>/<feature>/init.luau, requiring this file from there."
            )


def never_required(root, sources, realms, required):
    """`required` is every file some file in src/ requires; `shared` is not judged,
    because rules are written there before anything uses them."""
    specs = "".join(p.read_text() for p in sorted((root / "tests").rglob("*.luau")))
    started = [realms["server"], realms["client"]]
    for source in sources:
        rel = source.rel
        if source.realm not in ("server", "client") or rel in required or re.search(r"\.(server|client)\.luau?$", rel):
            continue
        parts = rel.split("/")
        if parts[-1] == "init.luau" and forbid.feature_of(rel, started) and len("/".join(parts[:-1]).split("/")) == 4:
            continue  # a feature's entry point, started by the bootstrap
        name = parts[-2] if parts[-1] == "init.luau" else parts[-1].rsplit(".", 1)[0]
        only_specs = re.search(rf"require\([^)\n]*\b{re.escape(name)}\b", specs)
        yield rel, 1, "module-never-required", (
            ("only a spec requires this module, so the game never uses it. " if only_specs else "nothing requires this module, so it never runs. ")
            + "Require it from the feature that needs it, or delete it."
        )


def _listed_assets(root):
    """IDs in assets.toml, the game's list, and in the table of docs/sounds.md, the kit's."""
    listed, sounds = root / "assets.toml", root / "docs" / "sounds.md"
    entries = tomllib.loads(listed.read_text()).get("asset", []) if listed.exists() else []
    known = {str(entry.get("id")).removeprefix("rbxassetid://") for entry in entries}
    if sounds.exists():
        known.update(re.findall(r"(?m)^\|[^|\n]*\|[ \t]*(\d+)[ \t]*\|", sounds.read_text()))
    return known | {"0"}


def unknown_assets(root, project_file, sources):
    known = _listed_assets(root)
    files = [(source.rel, source.code) for source in sources]
    files.append((project_file, (root / project_file).read_text()))
    for rel, code in files:
        found = {(code.count("\n", 0, m.start(1)) + 1, m.group(1)) for p in _ASSETS for m in re.finditer(p, code)}
        for line, asset in sorted(found):
            if asset not in known:
                yield rel, line, "unknown-asset", (
                    f"asset {asset} is not listed. A made-up ID fails silently: use one you checked and add it "
                    "to assets.toml. `rbxasset://` files ship with Studio and need no entry."
                )
