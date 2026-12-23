"""Talk to Roblox Studio: find the MCP launcher, keep its host alive, call its tools."""

import base64
import json
import os
import select
import shutil
import socket
import subprocess
import time

APP = "org.vinegarhq.Vinegar"
PORT = 13469  # Studio connects here; the first MCP process to run hosts it.
HELLO = {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "playtest", "version": "1"}}
NO_LAUNCHER = (
    "no Studio MCP launcher found. Put a `roblox-studio` or `roblox-studio-mcp` script on the PATH, or point "
    "STUDIO_MCP at one. It runs Studio's StudioMCP.exe inside the Vinegar sandbox; see "
    "https://github.com/Petri-Hub/lemon-pairing"
)


class StudioError(Exception):
    """Something the person running the playtest has to hear about, in one or two lines."""


class StudioHang(StudioError):
    """Studio stopped answering. Restarting it usually helps."""


def launcher():
    chosen = os.environ.get("STUDIO_MCP") or shutil.which("roblox-studio") or shutil.which("roblox-studio-mcp")
    if not chosen:
        raise StudioError(NO_LAUNCHER)
    if not os.access(chosen, os.X_OK):
        raise StudioError(f"STUDIO_MCP is `{chosen}`, which is not an executable file")
    return os.path.abspath(chosen)


def running():
    return subprocess.run(["pgrep", "-f", r"RobloxStudioBeta\.exe"], capture_output=True).returncode == 0


def start():
    """Start Studio from the home folder: the launcher later enters the folder Studio started in."""
    if not shutil.which("flatpak"):
        raise StudioError("Studio is closed and `flatpak` isn't installed, so it can't be started. Open Studio and retry")
    _detached(["flatpak", "run", APP])
    _until(running, 60, "Studio didn't start within 60 s. Start it with `flatpak run " + APP + "` to see why")
    time.sleep(8)  # the process exists well before the start page does


def kill():
    subprocess.run(["flatpak", "kill", APP], capture_output=True)
    _until(lambda: not running(), 30, "Studio didn't close after `flatpak kill`")
    time.sleep(2)


def ensure_host(command):
    """Studio drops when the process hosting its port ends, so the host outlives this run."""
    if _listening():
        return
    hello = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": HELLO})
    ready = json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"})
    # The repeated notification ends the pipeline once the launcher is gone, so dead hosts don't pile up.
    script = '(echo "$1"; while echo "$2"; do sleep 20; done) | "$3"'
    _detached(["sh", "-c", script, "host", hello, ready, command])
    _until(_listening, 30, f"the MCP host didn't start. Run `{command}` by hand to see its error")


class Client:
    def __init__(self, command):
        self.process = subprocess.Popen(
            [command], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            cwd=os.path.expanduser("~"), start_new_session=True,  # Ctrl+C must not cut the connection before cleanup
        )
        self.number = 0
        self.buffer = b""
        self._request("initialize", HELLO, 30)
        self._send({"method": "notifications/initialized"})

    def call(self, tool, limit=60, until=None, **arguments):
        """Returns (text, images). `text` is the tool's answer, errors included.

        Studio takes a new studio_id when Play starts, and the answer of the call that did it never comes.
        So `until` is asked about the Studio list while waiting; once it is true, returns (None, [])."""
        result = self._request("tools/call", {"name": tool, "arguments": arguments}, limit, until)
        if result is None:
            return None, []
        content = result.get("content", [])
        text = "\n".join(c.get("text", "") for c in content if c.get("type") == "text")
        images = [base64.b64decode(c["data"]) for c in content if c.get("type") == "image"]
        return (text if content else json.dumps(result.get("error", result))), images

    def close(self):
        self.process.kill()
        self.process.wait()

    def _send(self, message):
        try:
            self.process.stdin.write((json.dumps({"jsonrpc": "2.0", **message}) + "\n").encode())
            self.process.stdin.flush()
        except OSError:
            raise self._gone()

    def _ask(self, method, params):
        self.number += 1
        self._send({"id": self.number, "method": method, "params": params})
        return self.number

    def _request(self, method, params, limit, until=None):
        number = self._ask(method, params)
        probe = None
        next_probe = time.monotonic() + 1
        end = time.monotonic() + limit
        output = self.process.stdout.fileno()
        while time.monotonic() < end:
            while b"\n" in self.buffer:
                line, self.buffer = self.buffer.split(b"\n", 1)
                message = json.loads(line) if line.startswith(b"{") else {}
                if message.get("id") == number:
                    return message.get("result") or message
                if probe and message.get("id") == probe:
                    probe = None
                    content = message.get("result", {}).get("content", [])
                    if until("".join(c.get("text", "") for c in content)):
                        return None
            if until and not probe and time.monotonic() >= next_probe:
                probe = self._ask("tools/call", {"name": "list_roblox_studios", "arguments": {}})
                next_probe = time.monotonic() + 0.5
            if select.select([output], [], [], 0.2)[0]:
                chunk = os.read(output, 1 << 16)
                if not chunk:
                    raise self._gone()
                self.buffer += chunk
        raise StudioHang(f"Studio didn't answer `{params.get('name', method)}` within {limit} s")

    def _gone(self):
        self.process.kill()
        lines = self.process.stderr.read().decode(errors="replace").strip().splitlines()
        return StudioHang("the Studio MCP launcher stopped" + (f": {lines[-1]}" if lines else ""))


def _detached(command):
    subprocess.Popen(command, cwd=os.path.expanduser("~"), start_new_session=True,
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def _listening():
    with socket.socket() as probe:
        probe.settimeout(1)
        return probe.connect_ex(("127.0.0.1", PORT)) == 0


def _until(condition, seconds, failure):
    end = time.monotonic() + seconds
    while not condition():
        if time.monotonic() > end:
            raise StudioError(failure)
        time.sleep(1)
