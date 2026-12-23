"""Importing this makes the architecture checker's modules (luau, rojo, resolve) importable."""

import sys
from pathlib import Path

sys.path.append(str(Path(__file__).resolve().parent.parent / "architecture"))
