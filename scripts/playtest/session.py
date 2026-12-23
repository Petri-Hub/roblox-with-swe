"""One turn with the shared Studio: take the lock, open the place, play, and always clean up."""

import fcntl
import json
import os
import re
import subprocess
import tempfile
import time
from contextlib import contextmanager
from pathlib import Path

import luau
import studio
import team

PREFIX = "playtest-"  # marks the places this tool opens, so a crashed run's leftover can be closed


@contextmanager
def lock(label):
    """Machine-wide: agents in different projects share one Studio."""
    folder = os.environ.get("XDG_RUNTIME_DIR") or tempfile.gettempdir()
    with open(Path(folder) / "roblox-playtest.lock", "a+") as handle:
        try:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            handle.seek(0)
            holder = json.loads(handle.read() or "{}")
            held = int(time.time() - holder.get("since", time.time()))
            print(f"waiting for Studio: held by `{holder.get('label', '?')}` for {held} s", flush=True)
            fcntl.flock(handle, fcntl.LOCK_EX)
        handle.truncate(0)
        handle.write(json.dumps({"label": f"{label}, pid {os.getpid()}", "since": time.time()}))
        handle.flush()
        yield


class Session:
    def __init__(self, clock):
        self.clock = clock
        self.client = None
        self.id = None
        self.foreign = None  # None until we have seen what is open; then whether it is someone else's
        self.opening = False  # a place was asked for and may be open, or about to be
        self.playing = False
        self.team = None  # the two-player test, while one runs
        self.player = 1  # whose client a step drives

    def connect(self):
        command = studio.launcher()
        if not studio.running():
            studio.start()
        studio.ensure_host(command)
        self.client = studio.Client(command)

    def studios(self):
        text, _ = self.client.call("list_roblox_studios", limit=30)
        return listed(text)

    def current(self, wait=30):
        """The studio_id changes when a place opens or closes, so it is asked for each time."""
        end = time.monotonic() + wait
        while True:
            found = self.studios()
            if found:
                chosen = choose(found)
                self.id = chosen["id"]
                return chosen
            if time.monotonic() > end:
                raise studio.StudioHang(f"no Studio connected to the MCP server within {wait} s")
            time.sleep(1)

    def call(self, tool, limit=60, **arguments):
        if self.team and arguments.get("datamodel_type") in ("Server", "Client"):
            studio_id = self.team.id(arguments["datamodel_type"], self.player)
            return self.client.call(tool, limit=limit, studio_id=studio_id, **arguments)
        text, images = self.client.call(tool, limit=limit, studio_id=self.id, **arguments)
        # None: `until` answered for Studio. "Not connected": it reconnected under a new id, so nothing ran.
        if text is not None and "`studio_id` is not connected" in text:
            self.current()
            text, images = self.client.call(tool, limit=limit, studio_id=self.id, **arguments)
        return text, images

    def change(self, tool, done, limit, early=False, **arguments):
        """For calls that open, close, start or stop something. Studio sometimes reconnects while doing
        it and the answer is lost, so what happened is read from Studio before calling it a hang, and with
        `early` while waiting too. `early` is only for Play: a place is listed before its tools are ready.
        Returns the tool's answer, or None when Studio's state showed that it is done."""
        def happened(text):
            found = listed(text)
            return bool(found) and done(choose(found))

        try:
            text = self.call(tool, limit=limit, until=happened if early else None, **arguments)[0]
            if text is None:
                self.current()  # the new studio_id
            return text
        except studio.StudioHang:
            if done(self.current()):
                return None
            raise

    def lua(self, datamodel, code, seconds=25, repeatable=False):
        """`repeatable` code is sent again when the answer is lost, which happens while Studio is still
        switching after Play starts or stops. Never for a step's own code."""
        arguments = {"limit": seconds + 20, "code": code, "datamodel_type": datamodel, "timeout": seconds}
        end = time.monotonic() + seconds + 20
        while repeatable and not self.team and time.monotonic() < end:
            sent, began = self.id, time.monotonic()

            def lost(text):
                found = listed(text)
                return bool(found) and (choose(found)["id"] != sent or time.monotonic() - began > 6)

            text, _ = self.call("execute_luau", until=lost, **arguments)
            if text is not None:
                return text
            self.current()
        text, _ = self.call("execute_luau", **arguments)
        return text

    def open(self, place, root):
        self._close_leftover()
        self.opening = True
        end = time.monotonic() + 45
        while True:
            self.current()
            text = self.change("open_place", lambda s: s.get("file") == place.name, 45, file_path=str(place))
            if text is None or '"opened":true' in text.replace(" ", ""):
                break
            if not readable(place):
                raise studio.StudioError(
                    f"Studio's sandbox can't read {root}. Run this, then restart Studio:\n"
                    f"  flatpak override --user --filesystem={root} {studio.APP}"
                )
            if time.monotonic() > end:
                raise studio.StudioError(f"Studio couldn't open {place}: {text}")
            time.sleep(0.5)  # right after a place closes, Studio refuses to open the next one for a moment
        self._until(lambda: self.current().get("file") == place.name and self.lua("Edit", 'return "ok"') == "ok",
                    30, "the place opened but its tools never became ready")

    def play(self):
        self.playing = True
        text = self.change("start_stop_play", lambda s: s.get("mode") == "Play", 15, early=True, is_start=True)
        if text is not None and "Started" not in text:
            raise studio.StudioError(f"Play didn't start: {text}")

    def stop(self):
        """Back to Edit mode. What the play changed is gone, so the next play starts from the build."""
        self.end_team()
        if self.playing:  # Play may still be starting, and stopping it then gets no answer
            end = time.monotonic() + 10
            while self.current().get("mode") != "Play" and time.monotonic() < end:
                time.sleep(1)
        if self.current().get("mode") == "Play":
            self.change("start_stop_play", lambda s: s.get("mode") != "Play", 15, early=True, is_start=False)
        self.playing = False
        self.clock.lap("stop")

    def check_team(self):
        if self.team and self.team.starved:
            raise team.NoRoom(self.team.starved)

    def end_team(self):
        if self.team:
            self.team.end()
            self.team, self.player = None, 1

    def close(self):
        """Stop Play, undo the device simulation and close the place this run opened."""
        if not self.client:
            return
        try:
            self.client.close()  # an interrupted call may still be waiting on the old connection
            self.client = studio.Client(studio.launcher())
            self.end_team()  # even when the place it came from is gone
            if self.opening and self._ours_appears():
                self._shut()
        finally:
            self.client.close()
            self.client = None

    def _ours_appears(self):
        """An interrupted open can still finish a few seconds later, so give it that long."""
        end = time.monotonic() + 10
        while not str(self.current(wait=10).get("file", "")).startswith(PREFIX):
            if time.monotonic() > end:
                return False
            time.sleep(1)
        return True

    def _close_leftover(self):
        found = self.current()
        name = found.get("file") or found.get("name")
        self.foreign = bool(name) and not str(name).startswith(PREFIX)
        if self.foreign:
            raise studio.StudioError(
                f"Studio has `{name}` open, which playtest didn't open. Close that place in Studio, then run again"
            )
        if name:
            self._shut()

    def _shut(self):
        self.stop()
        self.lua("Edit", luau.DESKTOP, seconds=10, repeatable=True)
        self.call("save_place")  # our own copy in dist/; without it Studio asks before closing
        text = self.change("close_place", lambda s: not (s.get("file") or s.get("name")), 75)
        if text is not None and "closed" not in text:
            raise studio.StudioHang(f"the place didn't close: {text}")
        self.opening = False
        self.clock.lap("close")

    def _until(self, condition, seconds, failure):
        end = time.monotonic() + seconds
        while not condition():
            if time.monotonic() > end:
                raise studio.StudioHang(failure)
            time.sleep(1)


def listed(text):
    """The studios in the answer of list_roblox_studios."""
    try:
        return json.loads(text)["studios"]
    except (ValueError, KeyError, TypeError):
        return []


def choose(found):
    """The Studio to drive: the one with our place, else one on its start page."""
    free = [s for s in found if not s.get("name") and not s.get("file")]
    ours = [s for s in found if str(s.get("file", "")).startswith(PREFIX)]
    return (ours or free or found)[0]


def readable(path):
    """Whether Vinegar's Flatpak may read this path. Unknown (no flatpak) counts as yes."""
    try:
        shown = subprocess.run(["flatpak", "info", "--show-permissions", studio.APP],
                               capture_output=True, text=True, check=True).stdout
    except (OSError, subprocess.CalledProcessError):
        return True
    return allows(shown, Path(path).resolve(), Path.home())


def allows(permissions, path, home):
    entries = re.search(r"^filesystems=(.*)$", permissions, re.MULTILINE)
    named = {"host": Path("/"), "home": home, "~": home}
    for entry in (entries.group(1) if entries else "").split(";"):
        where = entry.split(":")[0]
        if where.startswith("xdg-"):
            folder, _, rest = where.partition("/")
            where = str(home / folder.removeprefix("xdg-").capitalize() / rest)
        base = named.get(where) or Path(where.replace("~", str(home), 1))
        if where and path.is_relative_to(base):
            return True
    return False
