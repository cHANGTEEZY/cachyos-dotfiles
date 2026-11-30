#!/usr/bin/env python3
"""Read or set a listener timeout in hypridle.conf.

hypridle's config is a list of anonymous `listener { ... }` blocks, so a
listener can only be identified by what it *does* — its `on-timeout` command.
This addresses blocks by a substring of that command rather than by position,
so reordering or adding listeners doesn't silently retarget an edit.

Usage:
    hypridle-timeout.py get <config> <marker>
    hypridle-timeout.py set <config> <marker> <seconds>

`get` prints the current timeout in seconds, or nothing if no block matches.
`set` rewrites in place and prints the new value.
"""

import re
import sys


def blocks(text):
    """Yield (start, end) character offsets of each top-level listener block."""
    for m in re.finditer(r"listener\s*\{", text):
        depth, i = 0, m.start()
        while i < len(text):
            if text[i] == "{":
                depth += 1
            elif text[i] == "}":
                depth -= 1
                if depth == 0:
                    yield m.start(), i + 1
                    break
            i += 1


def find(text, marker):
    for start, end in blocks(text):
        body = text[start:end]
        if marker in body:
            t = re.search(r"^\s*timeout\s*=\s*(\d+)", body, re.M)
            if t:
                return start, end, t
    return None


def main():
    if len(sys.argv) < 4:
        print(__doc__, file=sys.stderr)
        return 2

    action, path, marker = sys.argv[1], sys.argv[2], sys.argv[3]
    with open(path, encoding="utf-8") as fh:
        text = fh.read()

    hit = find(text, marker)
    if hit is None:
        print(f"no listener matching {marker!r}", file=sys.stderr)
        return 1
    start, end, t = hit

    if action == "get":
        print(t.group(1))
        return 0

    if action != "set" or len(sys.argv) < 5:
        print(__doc__, file=sys.stderr)
        return 2

    seconds = str(int(sys.argv[4]))
    body = text[start:end]
    # Only the first `timeout` in the matched block — a listener has exactly
    # one, and anchoring the count keeps a stray match in a comment harmless.
    new_body = re.sub(r"^(\s*timeout\s*=\s*)\d+", r"\g<1>" + seconds,
                      body, count=1, flags=re.M)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text[:start] + new_body + text[end:])
    print(seconds)
    return 0


if __name__ == "__main__":
    sys.exit(main())
