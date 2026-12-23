"""kit.toml says what the kit is; kit.lock records what it looked like at a version."""

import hashlib
import json
import tomllib

import checker  # noqa: F401
import luau
import resolve
import rojo
import surface

REALMS = ("server", "client", "shared")
LOCK = "kit.lock"


class ConfigError(Exception):
    pass


def manifest(root):
    path = root / "kit.toml"
    if not path.exists():
        raise ConfigError("kit.toml is missing: it lists the kit's parts and tools")
    kit = tomllib.loads(path.read_text())
    if "version" not in kit:
        raise ConfigError("kit.toml has no version")
    kit.setdefault("tools", [])
    kit.setdefault("part", [])
    return kit


def read_lock(root):
    path = root / LOCK
    if not path.exists():
        return None
    try:
        return json.loads(path.read_text())
    except json.JSONDecodeError as error:
        raise ConfigError(f"kit.lock is not JSON ({error}); generate it again, never merge it by hand") from error


def _files(root, path):
    base = root / path
    found = [base] if base.is_file() else sorted(base.rglob("*"))
    for file in found:
        if file.is_file() and "__pycache__" not in file.parts and file.name != ".DS_Store":
            yield file.relative_to(root).as_posix()


def part_folders(name):
    return [f"src/{realm}/{name}" for realm in REALMS]


def part_files(root, name):
    return [rel for folder in part_folders(name) for rel in _files(root, folder)]


def tool_files(root, kit):
    return [rel for tool in kit["tools"] for rel in _files(root, tool)]


def hash_of(root, rel):
    return hashlib.sha256((root / rel).read_bytes()).hexdigest()


class Project:
    """The part files of a project, with every require resolved."""

    def __init__(self, root, kit):
        self.root, self.kit = root, kit
        self.files = {part["name"]: part_files(root, part["name"]) for part in kit["part"]}
        self.game, self.mapped = rojo.build_tree(root / "default.project.json", root)

    def requires(self, rel):
        """Yield (line, required file or None) for each require that can be read."""
        node = self.mapped.get(self.root / rel)
        if node is None:
            return
        text = (self.root / rel).read_text()
        code = luau.scrub(text, keep_strings=True)
        aliases = resolve.collect_aliases(code, node, self.game)
        for line, expr in luau.find_requires(code, luau.scrub(text, keep_strings=False)):
            try:
                target = resolve.resolve_expr(expr, node, self.game, aliases)
            except resolve.RequireError:
                continue  # the architecture checker reports it
            if target.file and not target.opaque:
                yield line, target.file.relative_to(self.root).as_posix()

    def public(self, name):
        """init.luau files, what they require directly inside the part, and shared/."""
        files = self.files[name]
        found = {rel for rel in files if rel.startswith("src/shared/")}
        for rel in files:
            if rel.endswith("/init.luau"):
                found.add(rel)
                found.update(target for _, target in self.requires(rel) if target in files)
        return sorted(rel for rel in found if rel.endswith((".luau", ".lua")))

    def outside(self):
        """Yield (file, line, target) for a part that requires something of the game."""
        kit_files = {rel for files in self.files.values() for rel in files}
        for rel in sorted(kit_files):
            for line, target in self.requires(rel) if rel.endswith((".luau", ".lua")) else ():
                if target not in kit_files and not target.startswith("Packages/"):
                    yield rel, line, target

    def surface(self, rel):
        return surface.of((self.root / rel).read_text())


def build(project):
    """The content of a new kit.lock."""
    root, kit = project.root, project.kit
    files = [*tool_files(root, kit), *(rel for found in project.files.values() for rel in found)]
    return {
        "version": kit["version"],
        "files": {rel: hash_of(root, rel) for rel in sorted(files)},
        "surface": {
            rel: project.surface(rel) for part in sorted(project.files) for rel in project.public(part)
        },
    }


def newer(version, locked, broke):
    """Whether `version` may replace `locked`; after a break the major number must rise."""
    try:
        new = [int(n) for n in version.split(".")]
        old = [int(n) for n in locked.split(".")]
    except ValueError as error:
        raise ConfigError(f"a version is numbers with dots, such as 0.4.0: {error}") from error
    if not broke:
        return new > old
    return new[:1] > old[:1] if old[0] else new[:2] > old[:2]
