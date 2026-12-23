"""The project against kit.lock: what broke, and what changed."""

from typing import NamedTuple

import grew
import lock


class Comparison(NamedTuple):
    problems: list  # lines
    changed: dict  # {file: note}
    unused: list  # parts whose files were all deleted


def run(root, kit, locked):
    project = lock.Project(root, kit)
    yours = {rel for part in kit["part"] for rel in part.get("yours", [])}
    problems, changed, unused = [], {}, []
    for rel, line, target in project.outside():
        problems.append(f"{rel}:{line}: [part-requires-game] requires {target}. "
                        "A kit part can't depend on this game. Take what you need as an option.")
    gone = set()
    for name, files in project.files.items():
        folders = tuple(f"{folder}/" for folder in lock.part_folders(name))
        recorded = [rel for rel in locked["files"] if rel.startswith(folders)]
        if recorded and not files:
            unused.append(name)
            gone.update(recorded)
    present = [*lock.tool_files(root, kit), *(rel for files in project.files.values() for rel in files)]
    for rel in sorted(present):
        if rel not in yours and locked["files"].get(rel) != lock.hash_of(root, rel):
            changed[rel] = "" if rel in locked["files"] else "new file"
    tools = tuple(kit["tools"])
    for rel in sorted(set(locked["files"]) - set(present) - gone):
        if rel.startswith(tools):
            changed[rel] = "removed"
        elif rel.startswith("src/"):
            problems.append(f"{rel}: [file-removed] a file of a kit part is gone. Put it back.")
    for name in project.files:
        folders = tuple(f"{folder}/" for folder in lock.part_folders(name))
        before = {rel: old for rel, old in locked["surface"].items() if rel.startswith(folders)}
        here = {rel for rel in before if (root / rel).is_file()}
        after = {rel: project.surface(rel) for rel in sorted(here.union(project.public(name)))}
        part = list(before.values()), list(after.values())
        for rel in sorted(here):
            for found in grew.breaks(before[rel], after[rel], part):
                problems.append(f"{rel}: [{found.rule}] {found.message}. Keep it, and add a new option beside it.")
            if rel in changed:
                changed[rel] = grew.growth(before[rel], after[rel])
    return Comparison(problems, changed, unused)
