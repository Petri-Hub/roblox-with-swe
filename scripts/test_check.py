"""Tests for check.py, with fake commands: python3 scripts/test_check.py"""

import contextlib
import io
import os
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check  # noqa: E402


def fake(name, code, fails_on=None, shows=None):
    return check.Step(name, [sys.executable, "-c", code], fails_on, shows)


FAIL = "print('broken here'); raise SystemExit(1)"


class CheckTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        (self.root / "Packages").mkdir()

    def tearDown(self):
        shutil.rmtree(self.root)

    def run_check(self, *steps):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = check.main(self.root, steps=steps)
        return code, out.getvalue().splitlines()

    def test_a_passing_step_is_silent(self):
        code, lines = self.run_check(fake("lint", "print('noise')"))
        self.assertEqual((code, len(lines)), (0, 1))
        self.assertRegex(lines[0], r"^check: ok \(lint\) \d+\.\d s$")

    def test_one_failure_still_runs_the_others(self):
        later = fake("specs", "open('ran', 'w'); raise SystemExit(1)")
        code, lines = self.run_check(fake("types", FAIL), later)
        self.assertEqual(code, 1)
        self.assertTrue((self.root / "ran").exists())
        self.assertIn("broken here", lines)
        self.assertEqual(lines[-1], "check: failed: types, specs")

    def test_output_is_cut_at_40_lines(self):
        code, lines = self.run_check(fake("lint", "[print(i) for i in range(100)]; raise SystemExit(1)"))
        self.assertEqual(len(lines), 40 + 2)  # its name, the output, the verdict
        self.assertEqual((lines[1], lines[-2]), ("0", "99"))

    def test_a_deprecated_api_fails_although_the_command_passes(self):
        step = fake("types", "print('x.luau(1,1): DeprecatedApi: wait is deprecated')", "DeprecatedApi")
        code, lines = self.run_check(step)
        self.assertEqual(code, 1)
        self.assertEqual(lines[-1], "check: failed: types")

    def test_missing_packages(self):
        (self.root / "Packages").rmdir()
        code, lines = self.run_check(fake("lint", "open('ran', 'w')"))
        self.assertEqual((code, lines), (1, ["check: run `make packages` first"]))
        self.assertFalse((self.root / "ran").exists())


KIT = """
[[part]]
name = "core/ui"
plays = ["gallery"]

[[part]]
name = "core/other"
"""


class FinishTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        for folder in ("Packages", "playtests", "src", "tests"):
            (self.root / folder).mkdir()
        for name in ("gallery", "loot", "smoke"):
            (self.root / f"playtests/{name}.play").write_text("")
        (self.root / "kit.toml").write_text(KIT)
        self.changed = []
        self.real_changed, check.changed_files = check.changed_files, lambda root: self.changed
        self.environment = dict(os.environ)
        os.environ.pop("PLAYS", None)

    def tearDown(self):
        check.changed_files = self.real_changed
        os.environ.clear()
        os.environ.update(self.environment)
        shutil.rmtree(self.root)

    def finish(self, *steps, formatter=fake("format", "")):
        out = io.StringIO()
        player = lambda name: fake(f"play {name}", f"open('played-{name}', 'w'); print('shot {name}.png')", shows="")
        with contextlib.redirect_stdout(out):
            code = check.main(self.root, "finish", steps=steps, formatter=formatter, player=player)
        return code, out.getvalue()

    def played(self):
        return sorted(p.name.removeprefix("played-") for p in self.root.glob("played-*"))

    def test_an_unchanged_parts_play_is_skipped(self):
        code, out = self.finish()
        self.assertEqual((code, self.played()), (0, ["loot", "smoke"]))
        self.assertIn("shot loot.png", out)

    def test_a_changed_part_is_played(self):
        self.changed = ["src/client/core/ui/Button.luau"]
        self.finish()
        self.assertEqual(self.played(), ["gallery", "loot", "smoke"])

    def test_without_studio_it_names_what_was_left_out(self):
        os.environ["PLAYS"] = "none"
        code, out = self.finish()
        self.assertEqual((code, self.played()), (0, []))
        self.assertEqual(out.splitlines()[-1], "finish: ok, NOT PLAYED: loot, smoke")

    def test_nothing_is_played_after_a_failure(self):
        code, out = self.finish(fake("build", FAIL))
        self.assertEqual((code, self.played()), (1, []))
        self.assertEqual(out.splitlines()[-1], "finish: failed: build")

    def test_formatting_names_what_it_changed(self):
        code, out = self.finish(formatter=fake("format", "open('src/a.luau', 'w').write('x')"))
        self.assertIn("formatted: src/a.luau", out)


if __name__ == "__main__":
    unittest.main()
