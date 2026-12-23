"""How long each phase of a play took."""

import time


class Clock:
    def __init__(self):
        self.phases = {}  # name -> seconds, in the order first seen
        self.last = time.monotonic()

    def lap(self, name):
        """Books the time since the last lap to `name`."""
        now = time.monotonic()
        self.phases[name] = self.phases.get(name, 0) + now - self.last
        self.last = now

    def line(self):
        parts = ", ".join(f"{name} {seconds:.1f}" for name, seconds in self.phases.items())
        return f"seconds: {parts} (total {sum(self.phases.values()):.0f})"
