"""Self-test of what doesn't need Studio: parsing, path translation and the report.

Run: python3 scripts/playtest/test_playtest.py
"""

import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import audit  # noqa: E402
import clock  # noqa: E402
import output  # noqa: E402
import play  # noqa: E402
import report  # noqa: E402
import session  # noqa: E402
import steps  # noqa: E402
import studio  # noqa: E402
import targets  # noqa: E402
import team  # noqa: E402

FILES = {
    "ServerScriptService.Server.core.characters": "src/server/core/characters/init.luau",
    "StarterPlayer.StarterPlayerScripts.Client.ui.hud": "src/client/ui/hud.luau",
}


def problems_in(source):
    try:
        play.parse(source)
    except play.PlayError as error:
        return error.problems
    return []


class ParseTest(unittest.TestCase):
    def test_the_shipped_plays_are_valid(self):
        for path in (Path(__file__).resolve().parents[2] / "playtests").glob("*.play"):
            self.assertEqual(problems_in(path.read_text()), [], path.name)

    def test_indented_lines_continue_a_step_and_keep_their_line_numbers(self):
        first, second = play.parse("# hi\nserver\n  local a = 1\n\n  return #{a}\nwait 2  # short\n")
        self.assertEqual(first.args["code"], "local a = 1\n\nreturn #{a}")
        self.assertEqual(first.args["code_line"], 3)
        self.assertEqual((second.line, second.args["seconds"]), (6, 2.0))

    def test_expect_reads_its_side_and_timeout(self):
        step, plain = play.parse("expect server x == 1 within 20\nexpect client ready\n")
        self.assertEqual((step.args["side"], step.args["code"], step.args["within"]), ("server", "x == 1", 20))
        self.assertEqual(plain.args["within"], 5)

    def test_targets_and_paths(self):
        walk, teleport, click, shot = play.parse(
            "walk 1 -2.5 3\nteleport workspace.Chest\nclick game.Players.LocalPlayer.PlayerGui.Hud.Buy\n"
            "shot top from 0 9 0 at 1 1 1\n")
        self.assertEqual(walk.args["point"], [1, -2.5, 3])
        self.assertEqual(teleport.args["expression"], "workspace.Chest")
        self.assertEqual(click.args["path"], ["Hud", "Buy"])
        self.assertEqual((shot.args["from"], shot.args["at"]), ([0, 9, 0], [1, 1, 1]))

    def test_hover_points_like_click(self):
        path, expression = play.parse("hover Hud.Shop.Buy\nhover client _G.button() unless client _G.done\n")
        self.assertEqual(path.args["path"], ["Hud", "Shop", "Buy"])
        self.assertEqual(expression.args, {"expression": "_G.button()", "unless": "_G.done"})

    def test_use_and_tag_targets(self):
        use, walk, check = play.parse("use tag:Station[Kind=Stash]\nwalk tag:Exit\naudit\n")
        self.assertEqual((use.args["tag"], use.args["attribute"], use.args["value"]), ("Station", "Kind", "Stash"))
        self.assertIsNone(walk.args["attribute"])
        self.assertEqual(check.verb, "audit")
        self.assertIn('GetAttribute("Kind")', targets.every(use.args))
        for source in ("use 1 2 3", "use tag:", "audit now"):
            self.assertEqual(len(problems_in(source)), 1, source)

    def test_hold_unless_and_clicking_an_expression(self):
        hold, use, click = play.parse(
            "hold C|LeftControl until client character:GetAttribute('Crouching')\n"
            "use tag:Exit unless client _G.done\nclick client _G.button()\n")
        self.assertEqual(hold.args["keys"], ["C", "LeftControl"])
        self.assertEqual((use.args["tag"], use.args["unless"]), ("Exit", "_G.done"))
        self.assertEqual(click.args["expression"], "_G.button()")
        counted, noted = play.parse("key E unless client #list == 0\nwait 1 # a note\n")
        self.assertEqual((counted.args["unless"], noted.args["seconds"]), ("#list == 0", 1.0))
        self.assertEqual(len(problems_in("hold C")), 1)

    def test_a_2_gives_the_step_to_the_second_player(self):
        steps_ = play.parse("players 2\nclient2 return 1\nexpect client2 ready within 9\nkey2 E\nuse2 tag:Exit\n"
                            "shot2 a\nclient return 1\n")
        self.assertEqual([(s.verb, s.args.get("player", 1)) for s in steps_[1:]],
                         [("client", 2), ("expect", 2), ("key", 2), ("use", 2), ("shot", 2), ("client", 1)])
        self.assertEqual((steps_[2].args["side"], steps_[2].args["within"]), ("client", 9))
        self.assertTrue(play.two_players(steps_))

    def test_a_second_player_must_be_there(self):
        for source, fix in (
            ("key2 E", "without `players 2`"),
            ("join", "needs `players 2`"),
            ("players 2\nkey2 E\njoin", "after `join`"),
            ("players 2\njoin\njoin", "only `join` once"),
            ("wait 1\nplayers 2", "first line"),
            ("players 3", "write `players 2`"),
            ("players 2\nserver2 return 1", "unknown step `server2`"),
        ):
            found = problems_in(source)
            self.assertEqual(len(found), 1, source)
            self.assertIn(fix, found[0])

    def test_a_bad_line_is_named_with_its_fix(self):
        for source, fix in (
            ("wiat 1", "Did you mean `wait`"),
            ("key e", "Write `E`"),
            ("expect x == 1", "needs a side"),
            ("walk 1 2", "three numbers"),
            ("record a", "isn't supported"),
            ("  wait 1", "Remove the indent"),
            ("shot my shot", "shot NAME"),
        ):
            found = problems_in(source)
            self.assertEqual(len(found), 1, source)
            self.assertTrue(found[0].startswith("line 1:") and fix in found[0], found[0])


class OutputTest(unittest.TestCase):
    def test_the_sourcemap_gives_files_by_roblox_path(self):
        tree = {"name": "game", "children": [{"name": "ReplicatedStorage", "children": [
            {"name": "Config", "filePaths": ["src/shared/Config.luau"]}]}]}
        with tempfile.NamedTemporaryFile("w", suffix=".json") as handle:
            json.dump(tree, handle)
            handle.flush()
            self.assertEqual(output.sourcemap(handle.name), {"ReplicatedStorage.Config": "src/shared/Config.luau"})

    def test_paths_are_translated_and_repeats_counted(self):
        boom = ("MessageError", "ServerScriptService.Server.core.characters:12: boom")
        found = output.problems([
            boom, ("MessageInfo", "Stack Begin"), boom,
            ("MessageError", "Players.Bob.PlayerScripts.Client.ui.hud:3: nil"),
            ("MessageOutput", "just a print"),
        ], FILES)
        self.assertEqual(found, {
            ("error", "src/server/core/characters/init.luau:12: boom"): 2,
            ("error", "src/client/ui/hud.luau:3: nil"): 1,
        })

    def test_an_error_without_a_location_takes_it_from_the_stack(self):
        found = output.problems([
            ("MessageError", "bad thing"), ("MessageInfo", "Stack Begin"),
            ("MessageInfo", "Script 'ServerScriptService.Server.core.characters', Line 4"),
        ], FILES)
        self.assertEqual(list(found), [("error", "src/server/core/characters/init.luau:4: bad thing")])

    def test_errors_raised_by_steps_are_not_the_games(self):
        found = output.problems([
            ("MessageError", "bad"), ("MessageInfo", "Stack Begin"),
            ("MessageInfo", "Script 'AssistantCommand', Line 2"),
        ], FILES)
        self.assertEqual(found, {})


class StepTest(unittest.TestCase):
    def test_studio_lines_become_play_file_lines(self):
        self.assertEqual(steps.relabel("x.builtin_A.Tool:80: AssistantCommand:3: boom", 10), "line 12: boom")

    def test_the_left_side_of_a_lone_comparison(self):
        self.assertEqual(steps.left_side('a:Get("==") >= 2'), 'a:Get("==")')
        self.assertIsNone(steps.left_side("a == 1 and b"))
        self.assertIsNone(steps.left_side("f(a == 1)"))

    def test_use_on_a_phone_taps_and_presses_no_key(self):
        sent = []

        class Phone:
            def lua(self, side, code, **_):
                sent.append(code)
                return "ok E 0" if len(sent) == 1 else "ok"

            def call(self, tool, **_):
                raise AssertionError(f"{tool} would make the game take the phone for a keyboard")

        runner = steps.Runner(Phone(), Path("."))
        runner.phone = True
        runner.run(play.parse("use workspace.Chest")[0])
        self.assertIn(targets.TAP, sent)

    def test_sandbox_permissions(self):
        shown = "[Context]\nfilesystems=xdg-documents;~/lab:ro;/srv/x;\n"
        home = Path("/home/u")
        for path in ("/home/u/lab/kit", "/srv/x/y", "/home/u/Documents/z"):
            self.assertTrue(session.allows(shown, Path(path), home), path)
        self.assertFalse(session.allows(shown, Path("/home/u/other"), home))


class AuditTest(unittest.TestCase):
    def test_a_picture_is_black_flat_or_fine(self):
        self.assertIn("black", audit.judge([2, 4, 6] * 10))
        self.assertIn("flat", audit.judge([120, 121] * 10))
        self.assertIsNone(audit.judge([10, 90, 200] * 10))

    def test_findings_are_worst_first_and_at_most_twelve(self):
        answer = json.dumps([{"rank": n, "path": f"Hud.L{n}", "message": "bad", "more": n % 2} for n in range(20)])
        lines = audit.findings(answer, None)
        self.assertEqual((len(lines), lines[0]), (audit.LIMIT, "Hud.L19: bad (+1 more beside it)"))
        self.assertIn("more findings", lines[-1])


# Answers like Studio's MCP server: the Studio list at once, and never the call that starts Play.
SILENT = """#!/usr/bin/env python3
import json, sys
for line in sys.stdin:
    message = json.loads(line)
    name = message.get("params", {}).get("name")
    if "id" not in message or name == "start_stop_play":
        continue
    text = json.dumps({"studios": [{"id": "new", "mode": "Play"}]})
    print(json.dumps({"id": message["id"], "result": {"content": [{"type": "text", "text": text}]}}), flush=True)
"""


class WaitingTest(unittest.TestCase):
    def test_a_lost_answer_is_not_waited_for(self):
        with tempfile.TemporaryDirectory() as folder:
            launcher = Path(folder) / "launcher"
            launcher.write_text(SILENT)
            os.chmod(launcher, 0o755)
            client = studio.Client(str(launcher))
            try:
                seen = []
                answer = client.call("start_stop_play", limit=10, until=lambda text: seen.append(text) or True)
                self.assertEqual(answer, (None, []))
                self.assertEqual(session.listed(seen[0])[0]["mode"], "Play")
            finally:
                client.close()

    def test_our_place_is_chosen_over_the_start_page_and_others(self):
        mine, start, other = {"file": "playtest-a.rbxlx"}, {"name": ""}, {"name": "Lobby"}
        self.assertIs(session.choose([other, start, mine]), mine)
        self.assertIs(session.choose([other, start]), start)
        self.assertEqual(session.listed("not json"), [])

    def test_the_time_of_each_phase_adds_up(self):
        timer = clock.Clock()
        timer.phases = {"wait": 1.0, "open": 2.5}
        self.assertEqual(timer.line(), "seconds: wait 1.0, open 2.5 (total 4)")


class TeamTest(unittest.TestCase):
    def test_only_the_program_itself_is_found_to_be_killed(self):
        self.assertIn(os.getpid(), team.processes(Path(open("/proc/self/cmdline").read().split("\0")[0]).name))
        self.assertNotIn(os.getpid(), team.processes(Path(__file__).name))  # only an argument of `name`

    def test_each_side_and_player_goes_to_its_own_studio(self):
        running = team.Team(None)
        running.ids = {"Server": "s", 1: "one", 2: "two"}
        self.assertEqual([running.id("Server", 2), running.id("Client", 1), running.id("Client", 2)],
                         ["s", "one", "two"])


class ReportTest(unittest.TestCase):
    def test_a_clean_play_is_ok_even_with_warnings(self):
        result = report.Result(problems={("warning", "careful"): 2}, shots=["a.jpg"], numbers="parts 1")
        text = report.render(result, "log.txt")
        self.assertIn("WARNING x2 careful", text)
        self.assertEqual(text.splitlines()[-1], "playtest: ok")
        self.assertTrue(result.ok)

    def test_the_verdict_counts_and_the_report_stays_short(self):
        result = report.Result(failures=["line 2 expect: no"] * 2,
                               problems={("warning", f"w{i}"): 1 for i in range(50)} | {("error", "e" * 500): 1})
        lines = report.render(result, "log.txt").splitlines()
        self.assertEqual(len(lines), report.LIMIT)
        self.assertEqual(lines[-1], "playtest: 2 failed steps, 1 error")
        self.assertTrue(lines[2].startswith("ERROR"))
        self.assertLessEqual(max(map(len, lines)), report.WIDTH)


if __name__ == "__main__":
    unittest.main()
