"""Remove `const` from expressions that read a runtime palette token.

`AppColors` and `AppShadows` used to be compile-time constants. They are now
palette getters so the app can switch between light and dark at runtime, which
means any `const` expression containing one no longer compiles. This script
finds each such expression and drops the nearest enclosing `const` keyword.

Run from the repository root:

    python tool/strip_palette_const.py
"""

from __future__ import annotations

import pathlib
import re

TOKENS = ("AppColors.", "AppShadows.")
CONST = re.compile(r"\bconst\b")
OPEN = "([{"


def matching_close(text: str, start: int) -> int:
    """Index of the delimiter that closes the one at `start`."""
    pairs = {"(": ")", "[": "]", "{": "}"}
    opener = text[start]
    closer = pairs[opener]
    depth = 0
    i = start
    while i < len(text):
        ch = text[i]
        if ch in OPEN:
            depth += 1
        elif ch in ")]}":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return len(text) - 1


def enclosing_const(text: str, index: int) -> int | None:
    """Position of the innermost `const` whose expression holds `index`."""
    best = None
    for match in CONST.finditer(text, 0, index):
        # The expression starts at the first bracket after the keyword.
        j = match.end()
        while j < index and text[j] not in OPEN and text[j] != ";":
            j += 1
        if j >= index or text[j] == ";":
            continue
        end = matching_close(text, j)
        if j <= index <= end:
            best = match.start()
    return best


def strip(path: pathlib.Path) -> bool:
    text = path.read_text(encoding="utf-8")
    spans = []
    for token in TOKENS:
        for hit in re.finditer(re.escape(token), text):
            pos = enclosing_const(text, hit.start())
            if pos is not None:
                spans.append(pos)
    if not spans:
        return False
    for pos in sorted(set(spans), reverse=True):
        end = pos + len("const")
        while end < len(text) and text[end] == " ":
            end += 1
        text = text[:pos] + text[end:]
    path.write_text(text, encoding="utf-8")
    return True


def main() -> None:
    root = pathlib.Path(__file__).resolve().parent.parent
    changed = []
    for folder in ("lib", "test"):
        for path in (root / folder).rglob("*.dart"):
            if strip(path):
                changed.append(path.relative_to(root).as_posix())
    print(f"changed {len(changed)} files")
    for name in changed:
        print(f"  {name}")


if __name__ == "__main__":
    main()
