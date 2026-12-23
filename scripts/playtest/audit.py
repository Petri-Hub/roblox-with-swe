"""The `audit` step: what is wrong on screen, worst first."""

import json
import shutil
import statistics
import subprocess
import tempfile
from pathlib import Path

LIMIT = 12
# Studio gets them as one script, in this order.
SCRIPTS = [Path(__file__).with_name(name) for name in ("audit.luau", "audit_world.luau")]


def code(phone):
    return f"local phone = {'true' if phone else 'false'}\n" + "".join(s.read_text() for s in SCRIPTS)


def findings(answer, picture):
    """Lines for the report from the measurements and the screenshot, at most LIMIT."""
    found = [(f["rank"], f"{f['path']}: {f['message']}" + (f" (+{f['more']} more beside it)" if f["more"] else ""))
             for f in json.loads(answer)]
    flat = picture_problem(picture) if picture else None
    if flat:
        found.append((100, f"screen: {flat}"))
    found.sort(key=lambda item: -item[0])
    lines = [message for _, message in found[:LIMIT]]
    if len(found) > LIMIT:
        lines[-1] = f"... {len(found) - LIMIT + 1} more findings; fix these first"
    return lines


def picture_problem(jpeg):
    pixels = grey_pixels(jpeg)
    return judge(pixels) if pixels else None


def judge(pixels):
    """What is wrong with these grey levels (0 to 255), if anything."""
    mean, spread = statistics.fmean(pixels), statistics.pstdev(pixels)
    if mean < 11:
        return f"the picture is almost black (average brightness {mean:.0f} of 255)"
    if spread < 6:
        return f"the picture is almost one flat color (brightness varies by {spread:.0f} of 255)"
    return None


def grey_pixels(jpeg):
    """A small grey copy of the screenshot, with PIL or ffmpeg; None when neither exists."""
    with tempfile.NamedTemporaryFile(suffix=".jpg") as handle:
        handle.write(jpeg)
        handle.flush()
        try:
            from PIL import Image

            return list(Image.open(handle.name).convert("L").resize((64, 36)).tobytes())
        except ImportError:
            if not shutil.which("ffmpeg"):
                return None
        done = subprocess.run(["ffmpeg", "-v", "error", "-i", handle.name, "-vf", "scale=64:36,format=gray",
                               "-f", "rawvideo", "-"], capture_output=True)
        return list(done.stdout) or None
