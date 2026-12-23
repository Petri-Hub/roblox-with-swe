"""The configuration a game may write: python3 -m unittest, from this folder."""

import tomllib
import unittest

import checks
import rules
from test_architecture import ProjectTest

BAN = """
[[ban]]
name = "damage-goes-through-health"
files = ["src/server/**"]
except = ["src/server/player/health/**"]
pattern = ':TakeDamage\\('
reason = "Call Health.hurt, which also plays the sound."
bad = 'humanoid:TakeDamage(5)'
good = 'Health.hurt(player, 5)'
"""


class GameRuleTest(ProjectTest):
    def configure(self, extra):
        path = self.root / "architecture.toml"
        path.write_text(path.read_text() + extra)
        self.config = tomllib.loads(path.read_text())

    def test_a_raised_limit_is_reported_and_not_used(self):
        self.configure("\n[limits]\nmax_lines = 900\n")
        self.write("server/a/x/init.luau", "local x = 1\n" * 301)
        self.assertEqual(sorted(self.rules()), ["limit-loosened", "max-lines"])

    def test_a_lowered_limit_works(self):
        self.configure("\n[limits]\nmax_lines = 100\n")
        self.write("server/a/x/init.luau", "local x = 1\n" * 101)
        found = checks.run(self.root, self.config).found
        self.assertIn(("src/server/a/x/init.luau", "max-lines"), [(v.path, v.rule) for v in found])

    def test_a_ban_fires_and_respects_except_and_comments(self):
        self.configure(BAN)
        self.write("server/player/health/init.luau", "humanoid:TakeDamage(5)\n")
        self.write("server/a/x/init.luau", "-- humanoid:TakeDamage(5)\n")
        self.assertEqual(self.rules(), [])
        self.write("server/a/x/init.luau", "humanoid:TakeDamage(5)\n")
        self.assertEqual(self.rules(), ["damage-goes-through-health"])

    def assert_refused(self, extra, words):
        self.configure(extra)
        with self.assertRaisesRegex(rules.ConfigError, words):
            checks.run(self.root, self.config)

    def test_a_ban_that_never_fires(self):
        self.assert_refused(BAN.replace("humanoid:TakeDamage(5)", "humanoid.Health = 0"), "never fires")

    def test_a_ban_that_rejects_its_good_example(self):
        self.assert_refused(BAN.replace("Health.hurt(player, 5)", "a:TakeDamage(1)"), "good")

    def test_a_glob_that_matches_nothing(self):
        self.assert_refused(BAN.replace('["src/server/**"]', '["src/sever/**"]'), "matches nothing")

    def test_a_built_in_name_cannot_be_reused(self):
        self.assert_refused(BAN.replace("damage-goes-through-health", "shared-pure"), "built in now")

    def test_an_old_shared_pure_section(self):
        self.assert_refused("\n[shared_pure]\nforbidden = []\n", "built in now")

    def test_the_listing_names_game_rules(self):
        self.configure(BAN)
        text = "\n".join(rules.listing(self.root, self.config))
        for name in ("damage-goes-through-health", "shared-pure", "client-never-requires-server", "max-lines"):
            self.assertIn(name, text)


if __name__ == "__main__":
    unittest.main()
