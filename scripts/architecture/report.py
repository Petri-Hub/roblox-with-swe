"""Turn findings into output short enough to act on. The last line is the verdict."""

from collections import Counter

MAX_SHOWN = 20
MAX_PER_FILE = 3  # of one rule


def lines(found, allowed, final):
    total = Counter((v.path, v.rule) for v in found)
    seen, shown = Counter(), []  # (text, how many findings it stands for)
    for violation in found:
        key = violation.path, violation.rule
        seen[key] += 1
        hidden = total[key] - MAX_PER_FILE
        if seen[key] > MAX_PER_FILE:
            continue
        if seen[key] == MAX_PER_FILE and hidden > 0:
            shown.append((f"{violation} (+{hidden} more in this file)", 1 + hidden))
        else:
            shown.append((str(violation), 1))
    out = [text for text, _ in shown[:MAX_SHOWN]]
    if len(shown) > MAX_SHOWN:
        more = len(found) - sum(count for _, count in shown[:MAX_SHOWN])
        out.append(f"... {more} more; fix these first")
    if final:
        out += [f"allowed {a.path}:{a.line} {a.rule} {a.reason}" for a in allowed]
    exceptions = f"{len(allowed)} exception{'s' if len(allowed) != 1 else ''}"
    verdict = f"{len(found)} problem{'s' if len(found) != 1 else ''}" if found else "ok"
    out.append(f"architecture: {verdict}" + (f", {exceptions}" if allowed else ""))
    return out
