"""What counts as growing: every cell of the table, and the three default forms."""

import unittest
from pathlib import Path

import grew
import surface

PART = """
export type Name = "key" | "map"
export type Options = { a: string, b: number?, icon: Name?, on: ((index: number) -> ())? }
export type Button = { c: string, d: number?, set: (text: string) -> () }
return function(options: Options): Button
	local size = options.size or 24
	local sound = options.sound ~= false
	local gap = if options.gap == nil then 8 else options.gap
end
"""


def rules(before, after, old=PART):
    assert before in old, before
    new = old.replace(before, after)
    return sorted({b.rule for b in grew.breaks(surface.of(old), surface.of(new))})


class TableTest(unittest.TestCase):
    """Each row: the change, the part's text before and after, the rules that fire."""

    def check(self, rows):
        for what, before, after, expected in rows:
            with self.subTest(what):
                self.assertEqual(rules(before, after), expected)

    def test_on_an_input(self):
        self.check([
            ("new optional field", "a: string,", "a: string, z: string?,", []),
            ("new required field", "a: string,", "a: string, z: string,", ["option-required"]),
            ("field removed", "a: string, ", "", ["option-removed"]),
            ("field type changed", "a: string", "a: number", ["option-changed"]),
            ("required becomes optional", "a: string", "a: string?", []),
            ("optional becomes required", "b: number?", "b: number", ["option-required"]),
            ("word added", '"key" |', '"key" | "gem" |', []),
            ("word removed", '| "map"', "", ["option-changed"]),
            ("a new type in a union", "b: number?", "b: (number | string)?", []),
        ])

    def test_on_a_result(self):
        self.check([
            ("new optional field", "c: string,", "c: string, z: string?,", []),
            ("new required field", "c: string,", "c: string, z: string,", []),
            ("field removed", "c: string, ", "", ["option-removed"]),
            ("field type changed", "c: string", "c: number", ["option-changed"]),
            ("required becomes optional", "c: string", "c: string?", ["option-required"]),
            ("optional becomes required", "d: number?", "d: number", []),
            ("a new type in a union", "c: string", "c: string | number", ["option-changed"]),
        ])

    def test_quoted_words_a_result_holds_may_grow(self):
        old = 'export type Result = { kind: "a" | "b" }\n'
        self.assertEqual(rules('"b"', '"b" | "c"', old), [])
        self.assertEqual(rules(' | "b"', "", old), ["option-changed"])

    def test_function_parameters(self):
        set_ = "set: (text: string) -> ()"
        self.check([
            ("new optional parameter", set_, "set: (text: string, n: number?) -> ()", []),
            ("new required parameter", set_, "set: (text: string, n: number) -> ()", ["option-required"]),
            ("parameter removed", set_, "set: () -> ()", ["option-removed"]),
            # the game's callback receives it, so it is a result
            ("callback gets more", "(index: number) ->", "(index: number, extra: string) ->", []),
            ("callback gets a new type", "(index: number) ->", "(index: string) ->", ["option-changed"]),
        ])

    def test_members(self):
        old = "local M = {}\nfunction M.show(text: string)\nend\nfunction M.hide()\nend\nreturn M\n"
        self.assertEqual(rules("function M.hide()\nend\n", "", old), ["member-removed"])
        self.assertEqual(rules("text: string", "text: string, n: number?", old), [])
        self.assertEqual(rules("text: string", "text: string, n: number", old), ["option-required"])
        self.assertEqual(rules("return M", "function M.more()\nend\nreturn M", old), [])
        table = "local UI = {\n\twindow = Window,\n\tbar = { x = 1 },\n}\nreturn UI\n"
        self.assertEqual(rules("\twindow = Window,\n", "", table), ["member-removed"])

    def test_a_type_that_vanishes(self):
        self.assertEqual(rules("export type Name =", "type Name =", PART), ["option-removed"])

    def test_every_default_form(self):
        self.check([
            ("or changed", "options.size or 24", "options.size or 30", ["default-changed"]),
            ("or removed", "options.size or 24", "options.size", ["default-changed"]),
            ("not false removed", "options.sound ~= false", "options.sound", ["default-changed"]),
            ("if nil changed", "then 8 else", "then 9 else", ["default-changed"]),
            ("spaces only", "options.size or 24", "options.size  or  24", []),
        ])

    def test_an_option_that_had_no_default_gains_one(self):
        self.assertEqual(rules("options.size or 24", "options.size or 24, options.b or 1"), ["default-changed"])

    def test_a_new_option_with_a_default_is_fine(self):
        new = PART.replace("a: string,", "a: string, z: string?,").replace("end\n", 'local z = options.z or "x"\nend\n')
        self.assertEqual(list(grew.breaks(surface.of(PART), surface.of(new))), [])
        self.assertEqual(grew.growth(surface.of(PART), surface.of(new)), "new option z")


class KitSurfaceTest(unittest.TestCase):
    def test_every_part_file_compared_with_itself_gives_nothing(self):
        files = sorted((Path(__file__).resolve().parents[2] / "src").rglob("*.luau"))
        for path in files:
            with self.subTest(path.name):
                seen = surface.of(path.read_text())
                self.assertEqual(list(grew.breaks(seen, seen)), [])

    def test_a_new_icon_passes(self):
        icon = Path(__file__).resolve().parents[2] / "src/client/core/ui/Icons.luau"
        text = icon.read_text()
        new = text.replace('scrap = "nut",', 'scrap = "nut",\n\tbread = "croissant",', 1)
        self.assertNotEqual(new, text)
        self.assertEqual(list(grew.breaks(surface.of(text), surface.of(new))), [])


if __name__ == "__main__":
    unittest.main()
