"""Tests for check.py, with fake commands: python3 scripts/test_check.py"""

import contextlib
import io
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import check  # noqa: E402


def fake(name, code, fails_on=None):
    return check.Step(name, [sys.executable, "-c", code], fails_on)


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
            code = check.main(self.root, steps)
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


if __name__ == "__main__":
    unittest.main()
