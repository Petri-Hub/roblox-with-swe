"""The commands, on a small project with two parts."""

import contextlib
import importlib.util
import io
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location("kit_cli", HERE / "__main__.py")
cli = importlib.util.module_from_spec(_spec)
sys.path.insert(0, str(HERE))
_spec.loader.exec_module(cli)

SERVICES = 'local RS = game:GetService("ReplicatedStorage")\n'
FILES = {
    "kit.toml": 'version = "0.1.0"\ntools = ["scripts/check.py"]\n[[part]]\nname = "core/ui"\n'
                'yours = ["src/shared/core/ui/Theme.luau"]\n[[part]]\nname = "core/other"\n',
    "scripts/check.py": "print()\n",
    "src/client/core/ui/init.luau": "local Button = require(script.Button)\nreturn { button = Button }\n",
    "src/client/core/ui/Button.luau": SERVICES + "local Base = require(script.Parent.Base)\n"
        "local Theme = require(RS.Shared.core.ui.Theme)\nexport type Options = { text: string }\n"
        "return function(options: Options)\nend\n",
    "src/client/core/ui/Base.luau": "local Base = {}\nfunction Base.pad()\nend\nreturn Base\n",
    "src/shared/core/ui/Theme.luau": "local Theme = {}\nTheme.accent = 1\nTheme.gap = 2\nreturn Theme\n",
    "src/server/core/other/init.luau": "return {}\n",
    "src/shared/game/x/Config.luau": "return {}\n",
}
BUTTON = "src/client/core/ui/Button.luau"


class KitTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        for rel, text in FILES.items():
            self.write(rel, text)
        shutil.copy(HERE.parents[1] / "default.project.json", self.root / "default.project.json")

    def tearDown(self):
        shutil.rmtree(self.root)

    def write(self, rel, text):
        path = self.root / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def edit(self, rel, before, after):
        text = (self.root / rel).read_text()
        self.assertIn(before, text)
        self.write(rel, text.replace(before, after))

    def kit(self, command):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = cli.main([command, "--root", str(self.root)])
        return code, out.getvalue()

    def lock(self):
        code, out = self.kit("lock")
        self.assertEqual(code, 0, out)

    def test_without_a_lock(self):
        self.assertEqual(self.kit("check"), (0, "check-kit: no kit.lock yet\n"))
        self.assertIn(BUTTON, self.kit("changed")[1])

    def test_an_untouched_kit(self):
        self.lock()
        self.assertEqual(self.kit("check"), (0, "check-kit: ok\n"))
        self.assertEqual(self.kit("changed"), (0, "\n"))

    def test_the_surface_is_the_public_files(self):
        self.lock()
        seen = json.loads((self.root / "kit.lock").read_text())["surface"]
        self.assertIn(BUTTON, seen)
        self.assertNotIn("src/client/core/ui/Base.luau", seen)

    def test_growing_passes_and_is_listed(self):
        self.lock()
        self.edit(BUTTON, "text: string", "text: string, onHover: (() -> ())?")
        code, out = self.kit("check")
        self.assertEqual(code, 0, out)
        self.assertIn("new option onHover", out)
        self.assertIn("check-kit: ok, 1 file changed", out)
        self.assertEqual(self.kit("changed")[1], BUTTON + "\n")

    def test_breaking_fails(self):
        self.lock()
        self.edit(BUTTON, "text: string", "text: number")
        code, out = self.kit("check")
        self.assertEqual(code, 1)
        self.assertIn(f"{BUTTON}: [option-changed] Options.text was string and is number.", out)
        self.assertIn("check-kit: 1 problem, 1 file changed", out)

    def test_a_part_that_requires_the_game(self):
        self.lock()
        self.edit(BUTTON, "local Base", "local Config = require(RS.Shared.game.x.Config)\nlocal Base")
        code, out = self.kit("check")
        self.assertEqual(code, 1)
        self.assertIn("[part-requires-game] requires src/shared/game/x/Config.luau", out)
        self.assertEqual(self.kit("lock")[0], 1)

    def test_a_part_deleted_whole_passes_and_in_half_does_not(self):
        self.lock()
        (self.root / "src/server/core/other/init.luau").unlink()
        code, out = self.kit("check")
        self.assertEqual((code, out), (0, "core/other: not used here\ncheck-kit: ok\n"))
        (self.root / "src/client/core/ui/Base.luau").unlink()
        code, out = self.kit("check")
        self.assertEqual(code, 1)
        self.assertIn("Base.luau: [file-removed]", out)

    def test_a_file_that_is_yours(self):
        self.lock()
        self.edit("src/shared/core/ui/Theme.luau", "accent = 1", "accent = 3")
        self.assertEqual(self.kit("check"), (0, "check-kit: ok\n"))
        self.edit("src/shared/core/ui/Theme.luau", "Theme.gap = 2\n", "")
        code, out = self.kit("check")
        self.assertEqual(code, 1)
        self.assertIn("[member-removed] gap is gone", out)

    def test_a_changed_tool(self):
        self.lock()
        self.edit("scripts/check.py", "print()", "print(1)")
        self.assertEqual(self.kit("changed")[1], "scripts/check.py\n")

    def test_lock_needs_a_new_version(self):
        self.lock()
        self.assertEqual(self.kit("lock")[0], 1)
        self.edit("kit.toml", "0.1.0", "0.1.1")
        self.edit(BUTTON, "text: string", "text: number")
        code, out = self.kit("lock")
        self.assertEqual(code, 1)
        self.assertIn("minor while the major is 0", out)
        self.edit("kit.toml", "0.1.1", "0.2.0")
        self.lock()
        self.assertEqual(self.kit("check")[0], 0)

    def test_a_broken_lock_is_not_the_games_fault(self):
        self.write("kit.lock", "<<<<<<<\n")
        self.assertEqual(self.kit("check")[0], 2)


class ThisKitTest(unittest.TestCase):
    def test_no_part_depends_on_the_game(self):
        root = HERE.parents[1]
        self.assertEqual(list(cli.lock.Project(root, cli.lock.manifest(root)).outside()), [])


if __name__ == "__main__":
    unittest.main()
