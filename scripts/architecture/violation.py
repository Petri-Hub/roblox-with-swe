"""One finding, printed as `path:line: [rule] message`."""

from typing import NamedTuple


class Violation(NamedTuple):
    path: str
    line: int
    rule: str
    message: str

    def __str__(self):
        return f"{self.path}:{self.line}: [{self.rule}] {self.message}"
