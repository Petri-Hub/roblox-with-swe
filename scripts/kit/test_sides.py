"""Types split over files, with aliases for "may be left out" and for callbacks."""

import unittest

import grew
import surface

TYPES = """
export type NoSuchOption = "there is no option with this name"
export type Maybe<T> = (T | false)?
export type Handler<Part> = ((self: Part) -> ()) | (() -> ()) | false | nil
export type Piece = Maybe<(parent: Frame) -> ()>
export type Tokens = { accent: Color3, gap: number }
export type Skin = { name: string, tokens: Tokens }
export type SkinSpec = { name: string, styles: ((t: Tokens) -> Styles)?, [string]: NoSuchOption }
export type Styles = { button: Color3?, [string]: NoSuchOption }
"""
PARTS = """
local Types = require(script.Parent.Types)
type Maybe<T> = Types.Maybe<T>
type Handler<Part> = Types.Handler<Part>
export type RowButton = { text: string, [string]: NoSuchOption }
export type ButtonProps = {
	text: string, icon: Maybe<string>, onHover: Handler<Button>, button: Maybe<RowButton>,
	skin: Types.Skin?, [string]: NoSuchOption,
}
export type Button = { instance: TextButton, set: (change: ButtonChange) -> () }
export type ButtonChange = { text: string?, [string]: NoSuchOption }
export type Makers = { button: (props: ButtonProps) -> Button }
"""
# each file may have its own `Makers`
MAIN = "export type ListProps = { a: string }\nexport type Makers = { list: (props: ListProps) -> () }\n"
MAIN += "local UI = {}\nfunction UI.skin(spec: Types.SkinSpec): Types.Skin\nend\nreturn UI\n"


class PartTest(unittest.TestCase):
    def rules(self, before, after, text):
        self.assertIn(before, text)
        files = [TYPES, PARTS, MAIN]
        old = [surface.of(t) for t in files]
        new = [surface.of(t.replace(before, after, 1) if t == text else t) for t in files]
        index = files.index(text)
        return sorted({b.rule for b in grew.breaks(old[index], new[index], (old, new))})

    def check(self, text, rows):
        for what, before, after, expected in rows:
            with self.subTest(what):
                self.assertEqual(self.rules(before, after, text), expected)

    def test_options_a_game_writes(self):
        self.check(PARTS, [
            ("left out through an alias", "text: string, icon", "text: string, sub: Maybe<string>, icon", []),
            ("a callback alias", "text: string, icon", "text: string, onDeny: Handler<Button>, icon", []),
            ("a plain new option", "text: string, icon", "text: string, sub: string, icon", ["option-required"]),
            ("a nested option type", "RowButton = { text: string,", "RowButton = { text: string, n: number,",
             ["option-required"]),
            ("the guard is removed", "skin: Types.Skin?, [string]: NoSuchOption,", "skin: Types.Skin?,",
             ["option-changed"]),
        ])

    def test_every_makers_counts(self):
        self.check(MAIN, [("a plain new option", "a: string", "a: string, b: string", ["option-required"])])

    def test_what_a_game_reads_may_get_more(self):
        self.check(PARTS, [("a handle", "instance: TextButton,", "instance: TextButton, state: () -> (),", [])])
        self.check(TYPES, [
            ("a skin that is made and passed back", "name: string, tokens", "name: string, extra: number, tokens", []),
            ("a token a callback reads", "gap: number }", "gap: number, pad: number }", []),
            ("a style a callback writes", "button: Color3?,", "button: Color3?, row: Color3,", ["option-required"]),
        ])


if __name__ == "__main__":
    unittest.main()
