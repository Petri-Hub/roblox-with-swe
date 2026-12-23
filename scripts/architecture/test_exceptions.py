"""Exceptions, output and exit codes: python3 -m unittest, from this folder."""

import subprocess
import sys
import unittest
from pathlib import Path

import checks
import report
from test_architecture import ProjectTest
from violation import Violation


class ExceptionTest(ProjectTest):
    DYNAMIC = "local m = require(pick())"

    def code(self, text):
        self.write("server/a/x/init.luau", text)
        return self.rules()

    def test_on_the_line_and_on_the_line_above(self):
        mark = "-- architecture: allow require-dynamic loaded by name"
        self.assertEqual(self.code(f"{self.DYNAMIC} {mark}\n"), [])
        self.assertEqual(self.code(f"{mark}\n{self.DYNAMIC}\n"), [])
        self.assertEqual(len(checks.run(self.root, self.config).allowed), 1)

    def test_a_mark_after_code_does_not_speak_about_the_next_line(self):
        found = self.code(f"local a = 1 -- architecture: allow require-dynamic loaded by name\n{self.DYNAMIC}\n")
        self.assertEqual(sorted(found), ["allow-unused", "require-dynamic"])

    def test_a_mark_in_a_string_is_not_an_exception(self):
        found = self.code(f'local s = "-- architecture: allow require-dynamic loaded by name"\n{self.DYNAMIC}\n')
        self.assertEqual(found, ["require-dynamic"])

    def test_no_reason(self):
        found = self.code(f"{self.DYNAMIC} -- architecture: allow require-dynamic why not\n")
        self.assertEqual(sorted(found), ["allow-refused", "require-dynamic"])

    def test_an_unused_exception(self):
        self.assertEqual(self.code("-- architecture: allow require-dynamic loaded by name\n"), ["allow-unused"])

    def test_a_final_rule_exception_is_only_judged_at_the_end(self):
        self.write("server/a/x/init.luau", "-- architecture: allow remote-has-no-listener fired by plugin\n")
        self.assertEqual(self.rules(), [])
        self.assertEqual([v.rule for v in checks.run(self.root, self.config, final=True).found], ["allow-unused"])

    def test_a_refused_rule(self):
        self.write("shared/Loose.luau", "-- architecture: allow layout it is fine\n")
        self.assertEqual(sorted(self.rules()), ["allow-refused", "layout"])

    def test_max_lines_has_its_own_limit(self):
        mark = "-- architecture: allow max-lines 420 one generated table\n"
        self.assertEqual(self.code(mark + "local x = 1\n" * 400), [])
        self.assertEqual(self.code(mark + "local x = 1\n" * 420), ["max-lines"])
        self.assertEqual(self.code(mark + "local x = 1\n"), ["allow-unused"])
        self.assertEqual(sorted(self.code("local x = 1\n" * 400 + mark)), ["allow-refused", "max-lines"])


class OutputTest(ProjectTest):
    def test_long_output_is_cut_and_ends_with_the_verdict(self):
        found = [Violation(f"src/{f:02}.luau", line, "layout", "m") for f in range(10) for line in range(7)]
        out = report.lines(found, [], False)
        self.assertEqual(len(out), 20 + 2)
        self.assertTrue(out[2].endswith("(+4 more in this file)"))
        self.assertEqual(out[-2], f"... {70 - 6 * 7 - 2} more; fix these first")
        self.assertEqual(out[-1], "architecture: 70 problems")

    def test_exceptions_are_counted_and_listed_at_the_end(self):
        self.write("server/a/x/init.luau", "local m = require(pick()) -- architecture: allow require-dynamic loaded by name\n")
        result = checks.run(self.root, self.config)
        self.assertEqual(report.lines(result.found, result.allowed, False), ["architecture: ok, 1 exception"])
        self.assertIn("allowed src/server/a/x/init.luau:1 require-dynamic loaded by name",
                      report.lines(result.found, result.allowed, True))

    def exit_code(self):
        tool = str(Path(__file__).resolve().parent)
        done = subprocess.run([sys.executable, "-B", tool, "check", "--root", str(self.root)],
                              capture_output=True, text=True)
        return done.returncode, done.stdout + done.stderr

    def test_a_broken_configuration_exits_2(self):
        self.assertEqual(self.exit_code()[0], 0)
        (self.root / "architecture.toml").write_text("[project\n")
        self.assertEqual(self.exit_code()[0], 2)

    def test_a_crash_is_not_a_violation(self):
        (self.root / "architecture.toml").write_text("")
        code, out = self.exit_code()
        self.assertEqual(code, 2)
        self.assertIn("the tool failed, not your code", out)


if __name__ == "__main__":
    unittest.main()
