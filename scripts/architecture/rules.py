"""The rules in force: the ones shipped in defaults.toml plus the game's own.

A game may add `[[forbid]]` and `[[ban]]` rules and lower a limit, nothing else.
"""

import re
import tomllib
from pathlib import Path

import exceptions
import forbid
import luau
from violation import Violation

DEFAULTS = Path(__file__).with_name("defaults.toml")
# every built-in rule that is not written in defaults.toml, with what it means
CODED = {
    "require-unresolved": "A require path must name something Rojo builds.",
    "require-not-a-module": "A require must point to a ModuleScript, not a folder.",
    "require-dynamic": "A require is a plain instance path, so it can be checked.",
    "unmapped-file": "Rojo must load every source file.",
    "layout": "Source files live at <realm>/<family>/<feature>/.",
    "realm-entry": "A server or client feature needs an init.luau.",
    "no-cycles": "Features do not depend on each other in a loop.",
    "max-lines": "A module stays short. `max_lines` in architecture.toml may only lower the limit.",
    "plain-string-braces": "Interpolation needs backticks; a quoted string prints the braces.",
    "script-never-starts": "Only the two bootstraps are Scripts; anything else never runs.",
    "module-never-required": "A server or client module that nothing requires never runs.",
    "remote-has-no-listener": "A remote that is fired is listened to, and the reverse.",
    "unknown-asset": "An asset ID is one that somebody checked: assets.toml or docs/sounds.md.",
    "limit-loosened": "A limit may only be lowered.",
    "allow-unused": "An exception that silences nothing is deleted.",
    "allow-refused": "An exception needs a rule that accepts one, and a reason.",
}


class ConfigError(Exception):
    pass


def _shipped():
    return tomllib.loads(DEFAULTS.read_text())


def _built_in():
    shipped = _shipped()
    return {**CODED, **{r["name"]: r["reason"] for r in [*shipped["forbid"], *shipped["ban"]]}}


def _fires(rule, example):
    return re.search(rule["pattern"], luau.scrub(example, keep_strings=False))


def _check_game_rule(root, rule, kind):
    """A rule that can never fire is worse than none, because it looks like protection."""
    wanted = ("name", "from", "to") if kind == "forbid" else ("name", "files", "pattern", "reason", "bad", "good")
    if missing := [key for key in wanted if not rule.get(key)]:
        raise ConfigError(f"a [[{kind}]] rule is missing {', '.join(missing)}")
    name = rule["name"]
    if name in _built_in():
        raise ConfigError(f"`{name}`: this is built in now; delete it here")
    for glob in rule["from" if kind == "forbid" else "files"]:
        folders = []
        for part in glob.split("/")[:2]:
            if "*" in part:
                break
            folders.append(part)
        if folders and not root.joinpath(*folders).exists():
            raise ConfigError(f"`{name}`: {'/'.join(folders)} does not exist, so `{glob}` matches nothing")
    if kind != "ban":
        return
    try:
        bad, good = _fires(rule, rule["bad"]), _fires(rule, rule["good"])
    except re.error as error:
        raise ConfigError(f"`{name}`: pattern is not a regular expression: {error}") from error
    if not bad:
        raise ConfigError(f"`{name}`: pattern does not match its `bad` example, so it never fires")
    if good:
        raise ConfigError(f"`{name}`: pattern matches its `good` example")


def load(root, config):
    """(the merged rules, the violations the configuration itself has)."""
    if "shared_pure" in config:
        raise ConfigError("[shared_pure]: this is built in now; delete it here")
    for kind in ("forbid", "ban"):
        for rule in config.get(kind, []):
            _check_game_rule(root, rule, kind)
    shipped = _shipped()
    merged = {**config, "limits": dict(shipped["limits"])}
    for kind in ("forbid", "ban"):
        merged[kind] = [*shipped[kind], *config.get(kind, [])]
    found = []
    limit, default = config.get("limits", {}).get("max_lines"), shipped["limits"]["max_lines"]
    if limit is not None and limit > default:
        text = (root / "architecture.toml").read_text()
        match = re.search(r"(?m)^[ \t]*max_lines\b", text)
        found.append(Violation(
            "architecture.toml", luau.line_of(text, match.start()) if match else 1, "limit-loosened",
            f"max_lines = {limit} is above {default}. Delete it, and split the long file or give it its own exception.",
        ))
    elif limit is not None:
        merged["limits"]["max_lines"] = limit
    return merged, found


def banned(rules, rel, plain):
    """Yield (line, rule name, message) for each `[[ban]]` this file breaks."""
    for rule in rules:
        if not forbid.matches(rule["files"], rel) or forbid.matches(rule.get("except", []), rel):
            continue
        for match in re.finditer(rule["pattern"], plain):
            yield luau.line_of(plain, match.start()), rule["name"], f"`{match.group(0).strip()}`: {rule['reason']}"


def listing(root, config):
    """One line per rule: name, when it runs, whether `allow` works, what it is for."""
    merged, _ = load(root, config)
    reasons = {**CODED, **{r["name"]: r.get("reason", "") for r in [*merged["forbid"], *merged["ban"]]}}
    for name, reason in sorted(reasons.items()):
        when = "final" if name in exceptions.FINAL else "always"
        allow = "no allow" if name in exceptions.REFUSED else "allow"
        yield f"{name:30} {when:7} {allow:9} {reason}"
