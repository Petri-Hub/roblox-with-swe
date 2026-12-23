"""Two players: a multiplayer test in Studio, with a server and each client in a process of its own.

Studio's MCP server lists each of them as one more Studio, so a step runs on one by its studio_id.
"""

import os
import signal
import threading
import time

import luau
import studio

NEED_MB = 7000  # the server and two clients took 5.8 GB
FLOOR_MB = 1500  # below this the test is killed, before the computer starts to freeze
# The editor's start page and Assistant: about 2.6 GB that load a few seconds after a place opens, and that
# Studio works without. The test's own processes have none.
STUDIO = "RobloxStudioBeta.exe"
WEB_VIEWS = "msedgewebview2.exe"
TEST = 'game:GetService("StudioTestService")'
START = """task.spawn(function() game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync({players}, {{}}) end)
return "ok" """


class NoRoom(studio.StudioError):
    """Not enough memory for a second client. Only the play that asked for it fails."""


class Team:
    def __init__(self, session):
        self.session = session
        self.ids = {}  # "Server", 1, 2 -> studio_id
        self.before = None  # the Studio processes that are not the test's
        self.starved = None  # why the watchdog killed the test
        self.over = threading.Event()

    def id(self, datamodel, player):
        return self.ids["Server" if datamodel == "Server" else player]

    def start(self, players):
        make_room()
        self.before = processes(STUDIO)
        threading.Thread(target=self._watch, daemon=True).start()
        self.session.lua("Edit", START.format(players=players))
        self._find(["Server", *range(1, players + 1)])

    def join(self):
        """The second player arrives in a game that is already running."""
        self._run(self.ids["Server"], "Server", f'{TEST}:AddPlayers(1) return "ok"')
        self._find([2])

    def end(self):
        """Ends the test, and kills whatever of it doesn't close by itself."""
        if self.before is None:
            return
        try:
            if "Server" in self.ids and not self.starved:
                self._run(self.ids["Server"], "Server", f'task.delay(0.2, function() {TEST}:EndTest("done") end) return "ok"')
                end = time.monotonic() + 20
                while processes(STUDIO) - self.before and time.monotonic() < end:
                    time.sleep(0.5)
        except studio.StudioError:
            pass  # killed below
        finally:
            self.over.set()
            kill(processes(STUDIO) - self.before)
            self.before = None

    def _find(self, wanted):
        end = time.monotonic() + 90
        while missing := [who for who in wanted if who not in self.ids]:
            if self.starved:
                raise NoRoom(self.starved)
            if time.monotonic() > end:
                raise studio.StudioHang(f"the multiplayer test didn't connect {missing} within 90 s")
            for found in self.session.studios():
                if found.get("file") or found["id"] in self.ids.values():
                    continue
                who = self._who(found["id"], missing)
                if who is not None:
                    self.ids[who] = found["id"]
            time.sleep(1)

    def _who(self, studio_id, missing):
        """"Server" or the player's number; None while that process is still loading."""
        checks = [(n, "Client", 'return game:GetService("Players").LocalPlayer.Name', f"Player{n}")
                  for n in missing if n != "Server"]
        if "Server" in missing:
            checks.append(("Server", "Server", 'return tostring(game:GetService("RunService"):IsServer())', "true"))
        for who, datamodel, code, answer in checks:
            try:
                if self._run(studio_id, datamodel, code) == answer:
                    return who
            except studio.StudioHang:
                pass
        return None

    def _run(self, studio_id, datamodel, code):
        text, _ = self.session.client.call("execute_luau", limit=8, studio_id=studio_id, code=code,
                                           datamodel_type=datamodel, timeout=5)
        return text

    def _watch(self):
        while not self.over.wait(0.5):
            kill(processes(WEB_VIEWS))
            left = available()
            if left < FLOOR_MB and self.before is not None:
                self.starved = (f"the two-player test was stopped with {left} MB of memory left. "
                                "Close other programs and run it again")
                kill(processes(STUDIO) - self.before)
                return


def make_room():
    end = time.monotonic() + 15
    while True:  # they may still be loading, and freed memory takes a moment to show
        kill(processes(WEB_VIEWS))
        time.sleep(1)
        if available() >= NEED_MB or time.monotonic() > end:
            break
    if available() < NEED_MB:
        raise NoRoom(f"two players need {NEED_MB} MB of free memory and there are {available()} MB. "
                     "Close other programs and run it again")


def available():
    with open("/proc/meminfo") as handle:
        return next(int(line.split()[1]) // 1024 for line in handle if line.startswith("MemAvailable"))


def processes(program):
    """The processes running this program. Matched on the program itself: these get killed, and a shell
    command that merely mentions the name must not."""
    found = set()
    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        try:
            with open(f"/proc/{entry}/cmdline", "rb") as handle:
                started = handle.read(4096).split(b"\0")[0]
        except OSError:
            continue
        if started.replace(b"\\", b"/").rsplit(b"/", 1)[-1] == program.encode():
            found.add(int(entry))
    return found


def kill(pids):
    for pid in pids:
        try:
            os.kill(pid, signal.SIGKILL)
        except OSError:
            pass
