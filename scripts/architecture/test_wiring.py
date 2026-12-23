"""Code that does nothing in the game: python3 -m unittest, from this folder."""

import unittest

import checks
from test_architecture import SERVICES, ProjectTest


class WiringTest(ProjectTest):
    def final(self):
        return [v.rule for v in checks.run(self.root, self.config, final=True).found]

    def wiring(self, server="", client=""):
        """One feature with this code on each side."""
        self.write("server/a/x/init.luau", SERVICES + server)
        self.write("client/a/x/init.luau", SERVICES + client)
        return self.final()

    def test_the_project_is_clean_at_the_end_too(self):
        self.assertEqual(self.final(), [])

    def test_a_second_script_never_starts(self):
        self.write("server/a/x/init.luau", "return {}\n")
        self.write("server/a/x/Loop.server.luau", "return {}\n")
        self.assertEqual(self.rules(), ["script-never-starts"])

    def test_a_module_nobody_requires(self):
        self.write("server/a/x/init.luau", "return require(script.Used)\n")
        self.write("server/a/x/Used.luau", "return {}\n")
        self.assertEqual(self.final(), [])
        self.write("server/a/x/Unused.luau", "return {}\n")
        self.assertEqual(self.final(), ["module-never-required"])

    def test_final_rules_are_silent_while_the_work_goes_on(self):
        self.write("server/a/x/init.luau", "return {}\n")
        self.write("server/a/x/Unused.luau", "return {}\n")
        self.assertEqual(self.rules(), [])

    def test_a_shared_module_only_a_spec_requires_is_quiet(self):
        self.write("shared/a/x/Sum.luau", "return {}\n")
        (self.root / "tests/specs/Sum.spec.luau").write_text("local Sum = require(Shared.a.x.Sum)\n")
        self.assertEqual(self.final(), [])

    def test_a_dynamic_require_may_load_anything(self):
        self.write("server/a/x/init.luau",
                   "local m = require(pick()) -- architecture: allow require-dynamic levels are loaded by name\n")
        self.write("server/a/x/Level.luau", "return {}\n")
        self.assertEqual(self.final(), [])

    def test_a_remote_nobody_listens_to(self):
        make = 'local intent = Instance.new("RemoteEvent")\nintent.Name = "%s"\nintent.Parent = workspace\n'
        listen = "intent.OnServerEvent:Connect(print)\n"
        fire = 'local intent = workspace:WaitForChild("Throw")\nintent:FireServer()\n'
        self.assertEqual(self.wiring(make % "Throw" + listen, fire), [])
        self.assertEqual(self.wiring(make % "Throw", fire), ["remote-has-no-listener"])
        self.assertEqual(self.wiring(make % "Throw" + listen), ["remote-has-no-listener"])

    def test_a_remote_received_as_an_argument_is_not_judged(self):
        server = 'local folder = Instance.new("Folder")\nfolder.Name = "Remotes"\nlocal function connect(remote)\n\tremote.OnServerEvent:Connect(print)\nend\n'
        client = 'local intent = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")\nintent:FireServer()\n'
        self.assertEqual(self.wiring(server, client), [])

    def test_an_asset_that_is_not_listed(self):
        (self.root / "assets.toml").write_text('[[asset]]\nid = 123456\nkind = "audio"\nname = "a"\nsource = "b"\n')
        fine = 'local s = Instance.new("Sound")\ns.SoundId = "rbxassetid://123456"\ns.SoundId = "rbxasset://sounds/a.ogg"\n'
        self.assertEqual(self.wiring(fine), [])
        self.assertEqual(self.wiring('local s = { SoundId = "rbxassetid://999999" }\n'), ["unknown-asset"])
        self.assertEqual(self.wiring("local s = { MeshId = 999999 }\n"), ["unknown-asset"])

    def test_a_sound_in_the_kits_list_passes(self):
        self.assertEqual(self.wiring('local s = { SoundId = "rbxassetid://84213941977708" }\n'), [])


if __name__ == "__main__":
    unittest.main()
