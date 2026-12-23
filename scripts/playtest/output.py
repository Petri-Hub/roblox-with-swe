"""Studio's output: errors and warnings counted once each, with Roblox paths turned into files."""

import json
import re
from pathlib import Path

ROOTS = ("ServerScriptService", "ServerStorage", "ReplicatedStorage", "ReplicatedFirst", "StarterPlayer",
         "StarterGui", "StarterPack", "Players", "Workspace")
LOCATION = re.compile(rf"\b((?:{'|'.join(ROOTS)})\.[^:\n']+?):(\d+)")
STACK = re.compile(r"Script '([^']+)', Line (\d+)")
# Roblox's own scripts failing, mostly in tests with two players. A game has no code in CoreGui.
NOISE = ("CoreGuiChatConnections has not been registered", "[Roblox][", "CoreGui.RobloxGui.")
LEVELS = {"MessageError": "error", "MessageWarning": "warning"}


def sourcemap(path):
    """Roblox path (without "game.") to source file, from `rojo sourcemap`."""
    files = {}

    def walk(node, parents):
        here = [*parents, node["name"]]
        scripts = [f for f in node.get("filePaths", []) if f.endswith((".luau", ".lua"))]
        if scripts:
            files[".".join(here)] = Path(scripts[0]).as_posix()
        for child in node.get("children", []):
            walk(child, here)

    for child in json.loads(Path(path).read_text()).get("children", []):
        walk(child, [])
    return files


def translate(message, files):
    def replace(match):
        where = re.sub(r"^Players\.[^.]+\.PlayerScripts\.", "StarterPlayer.StarterPlayerScripts.", match.group(1))
        where = re.sub(r"^Players\.[^.]+\.PlayerGui\.", "StarterGui.", where)
        return f"{files.get(where, match.group(1))}:{match.group(2)}"

    return LOCATION.sub(replace, message)


def problems(history, files):
    """{(level, message): count} from (messageType, message) pairs, in the order first seen."""
    found = []
    last = None
    for kind, message in history:
        if kind in LEVELS:
            last = [LEVELS[kind], message]
            found.append(last)
        elif last and (frame := STACK.search(message)):
            # An error whose text has no location gets the first one of its stack.
            if not LOCATION.search(last[1]):
                last[1] = f"{frame.group(1)}:{frame.group(2)}: {last[1]}"
            last = None
        elif message != "Stack Begin":
            last = None
    counts = {}
    for level, message in found:
        # What our own steps raise is already reported as a failed step.
        if "AssistantCommand" in message or "builtin_Assistant" in message or any(n in message for n in NOISE):
            continue
        key = (level, translate(" ".join(message.split()), files))
        counts[key] = counts.get(key, 0) + 1
    return counts
