"""Run one step against a playing Studio. A step that fails raises StepFailed."""

import re
import time

import audit
import luau
import targets

SIDE = {"server": "Server", "client": "Client"}
COMPARISON = re.compile(r"==|~=|>=|<=|<|>")


class StepFailed(Exception):
    pass


def clean(message):
    """Drop the paths of Studio's own tool scripts from an error it returns."""
    return re.sub(r"(?:\S*builtin_\S+?:\d+: )+", "", message).strip()


def relabel(message, code_line):
    """Turn "AssistantCommand:3: boom" into the line of the .play file."""
    return re.sub(r"(?:\S*)AssistantCommand:(\d+):",
                  lambda m: f"line {code_line + int(m.group(1)) - 1}:", clean(message))


def left_side(expression):
    """The left of a lone comparison, whose value explains a `false` better than `false` does."""
    depth, quote = 0, ""
    for index, char in enumerate(expression):
        if quote:
            quote = "" if char == quote and expression[index - 1] != "\\" else quote
        elif char in "\"'`":
            quote = char
        elif char in "([{":
            depth += 1
        elif char in ")]}":
            depth -= 1
        elif depth == 0 and COMPARISON.match(expression, index):
            if re.search(r"\b(and|or|not)\b", expression):
                return None
            return expression[:index].strip()
    return None


class Runner:
    def __init__(self, session, folder):
        self.session = session
        self.folder = folder
        self.values = []  # (line, side, what the step returned)
        self.shots = []
        self.phone = False
        self.held = []  # (key, is it still down) for `release`

    def run(self, step):
        """Returns nothing; raises StepFailed with what was expected and what was seen."""
        self.session.player = step.args.get("player", 1)
        if "unless" in step.args:
            error, done, _ = self.evaluate("client", f"return {step.args['unless']}", step.line)
            if done and not error:
                return
        getattr(self, f"_{step.verb}")(step, step.args)

    def evaluate(self, side, code, code_line):
        """Returns (error, truthy, shown values)."""
        text = self.session.lua(SIDE[side], luau.step(code))
        if text[:1] in ("T", "F"):
            return None, text[0] == "T", text[1:]
        return relabel(text.removeprefix("E"), code_line), False, ""

    def _server(self, step, args):
        error, _, shown = self.evaluate(args["side"], args["code"], args["code_line"])
        if error:
            raise StepFailed(error)
        if shown:
            self.values.append((step.line, args["side"] + ("2" if "player" in args else ""), shown))

    _client = _server

    def _expect(self, step, args):
        code = f"return {args['code']}"
        end = time.monotonic() + args["within"]
        while True:
            error, truthy, shown = self.evaluate(args["side"], code, args["code_line"])
            if truthy:
                return
            if time.monotonic() >= end:
                break
            time.sleep(0.2)
        seen = error or shown or "nil"
        left = left_side(args["code"])
        if left and not error:
            _, _, value = self.evaluate(args["side"], f"return {left}", args["code_line"])
            seen += f" ({left} is {value or 'nil'})"
        raise StepFailed(f"expected {args['code']}, saw {seen} after {args['within']:g} s")

    def _walk(self, step, args):
        point = args.get("point")
        if not point:
            found = self.session.lua("Client", luau.approach(targets.nearest(args, step.text), step.text))
            if not found.startswith("P "):
                raise StepFailed(relabel(found.removeprefix("E"), step.line))
            point = [float(n) for n in found[2:].split()]
        if 0 <= float(self.session.lua("Client", luau.distance_to(point))) <= 2:
            return  # already there, and Studio finds no route to where the character stands
        where = dict(zip("xyz", point))
        text, _ = self.session.call("character_navigation", limit=60, datamodel_type="Client", **where)
        if "Success" not in text:
            raise StepFailed(clean(text))
        left = float(self.session.lua("Client", luau.distance_to(point)))
        if not 0 <= left <= 6:
            raise StepFailed(f"the character stopped {left:.0f} studs short of {step.text}")

    def _teleport(self, step, args):
        if "point" in args:
            code = luau.teleport_point(args["point"])
        else:
            code = luau.teleport_beside(targets.nearest(args, step.text), step.text)
        result = self.session.lua("Client", code)
        if result != "ok":
            raise StepFailed(relabel(result.removeprefix("E"), step.line))
        time.sleep(0.5)  # physics settles and the server receives the new position

    def _use(self, step, args):
        found = self.session.lua("Client", targets.stand_by_prompt(args, step.text))
        if not found.startswith("ok "):
            raise StepFailed(relabel(found.removeprefix("E"), step.line))
        _, key, hold = found.split()
        if self.phone:
            # a key press would make the game take the phone for a keyboard and label its buttons for one
            self.session.lua("Client", targets.TAP)
            time.sleep(float(hold) + 0.7)
        else:
            self._key(step, {"key": key, "seconds": float(hold) + 0.3 if float(hold) else 0})
        if self.session.lua("Client", targets.USED) != "ok":
            how = "tapped" if self.phone else f"held {key} on"
            raise StepFailed(f"{how} the shown prompt of {step.text}, and it didn't trigger")

    def _audit(self, step, args):
        answer = self.session.lua("Client", audit.code(self.phone), seconds=25)
        if not answer.startswith("["):
            raise StepFailed(f"the audit itself failed: {clean(answer)}")
        _, images = self._capture("audit")
        found = audit.findings(answer, images[0] if images else None)
        if found:
            count = f"{len(found)} finding{'s' if len(found) > 1 else ''} on {'phone' if self.phone else 'desktop'}"
            raise StepFailed("\n".join([count, *(f"  - {line}" for line in found)]))

    def _key(self, step, args):
        key, left = args["key"], int(args["seconds"] * 1000)
        if not left:
            actions = [{"action": "keyPress", "key_code": key}]
        else:
            actions = [{"action": "keyDown", "key_code": key}]
            while left > 0:
                actions.append({"action": "wait", "wait_time_ms": min(left, 10000)})
                left -= 10000
            actions.append({"action": "keyUp", "key_code": key})
        self._input("user_keyboard_input", actions)

    def _hold(self, step, args):
        """Tries each key, as something held down or as a switch, until the expression is true."""
        for key in args["keys"]:
            for down in (True, False):
                self._input("user_keyboard_input", [{"action": "keyDown" if down else "keyUp", "key_code": key}])
                time.sleep(0.3)
                error, worked, _ = self.evaluate("client", f"return {args['until']}", step.line)
                if worked:
                    self.held.append((key, down))
                    return
        raise StepFailed(f"none of {', '.join(args['keys'])} made {args['until']} true" + (f": {error}" if error else ""))

    def _release(self, step, args):
        while self.held:
            key, down = self.held.pop()
            self._input("user_keyboard_input", [{"action": "keyUp" if down else "keyPress", "key_code": key}])

    def _click(self, step, args):
        self._point(step, args, {"action": "mouseButtonClick", "mouse_button": "left"})

    def _hover(self, step, args):
        self._point(step, args, {"action": "moveTo"})

    def _point(self, step, args, mouse):
        """Sends a mouse action to a GUI object or to what an expression returns."""
        if "expression" in args:
            return self._point_at(step, args["expression"], mouse)
        end = time.monotonic() + 5
        while not (found := self.session.lua("Client", luau.find_gui(args["path"]))).startswith("ok"):
            if time.monotonic() > end:
                raise StepFailed(f"can't {step.verb} {step.text}: {clean(found)}")
            time.sleep(0.2)
        x, y = (int(n) for n in found.split()[1:])
        self.session.lua("Client", luau.aim(x, y))
        try:
            self._input("user_mouse_input",
                        [{**mouse, "instance_path": "LocalPlayer.PlayerGui.PlaytestAim.Point"}])
        finally:
            self.session.lua("Client", luau.AIMED)

    def _point_at(self, step, expression, mouse):
        found = self.session.lua("Client", targets.point_on(expression))
        if not found.startswith("P "):
            raise StepFailed(relabel(found.removeprefix("E"), step.line))
        _, x, y = found.split()
        self._input("user_mouse_input", [{**mouse, "x": int(x), "y": int(y)}])

    def _input(self, tool, actions):
        text, _ = self.session.call(tool, limit=60, datamodel_type="Client", actions=actions)
        if "Success" not in text:
            raise StepFailed(clean(text))
        time.sleep(0.3)  # let the game react before the next step

    def _shot(self, step, args):
        camera = {"camera_position": args["from"], "look_at_position": args["at"]} if args["from"] else {}
        text, images = self._capture(args["name"], **camera)
        if not images:
            raise StepFailed(clean(text))
        path = self.folder / f"{args['name']}.jpg"
        path.write_bytes(images[0])
        self.shots.append(path)

    def _capture(self, name, **camera):
        self.session.lua("Client", targets.UNCOVER)
        try:
            return self.session.call("screen_capture", limit=60, datamodel_type="Client", capture_id=name, **camera)
        finally:
            self.session.lua("Client", targets.RECOVER)

    def _device(self, step, args):
        result = self.session.lua("Client", luau.PHONE if args["device"] == "phone" else luau.DESKTOP)
        if result != "ok":
            raise StepFailed(clean(result))
        self.phone = args["device"] == "phone"

    def _players(self, step, args):
        pass  # read before Play starts

    def _wait(self, step, args):
        time.sleep(args["seconds"])
