"""Compose the GitHub release body for a PhotoSpot version.

Usage (CI calls this):

    python3 tool/release_notes.py 1.0.40 \
        --apk photospot-1.0.40.apk --sha <hex> --size <bytes> > notes.md

The notes come from CHANGELOG.md, so a release page says the same thing the
changelog does. The install steps and the SHA-256 are always appended: the app
verifies the downloaded package against that hash before installing it, and a
person downloading by hand needs the same number.
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = "0x-Shadow/PhotoSpots"


def changelog_section(version: str) -> str:
    changelog = ROOT / "CHANGELOG.md"
    if not changelog.exists():
        return ""
    text = changelog.read_text(encoding="utf-8")
    heading = re.compile(
        rf"^##\s*\[?{re.escape(version)}\]?[^\n]*\n(.*?)(?=^##\s|\Z)",
        re.MULTILINE | re.DOTALL,
    )
    match = heading.search(text)
    if not match:
        return ""
    body = match.group(1).strip()
    # Drop reference-style link lines such as "[1.0.40]: https://…".
    body = "\n".join(
        line for line in body.splitlines() if not re.match(r"^\[[^\]]+\]:\s", line)
    )
    return body.strip()


def human_size(size: int | None) -> str:
    if not size:
        return ""
    return f"{size / (1024 * 1024):.1f} MB"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("version")
    parser.add_argument("--apk", default="")
    parser.add_argument("--sha", default="")
    parser.add_argument("--size", type=int, default=0)
    args = parser.parse_args()

    apk = args.apk or f"photospot-{args.version}.apk"
    size = human_size(args.size)

    notes = changelog_section(args.version)
    if not notes:
        notes = "Maintenance release. See the commits below for the full list."

    lines = [
        notes,
        "",
        f"## Install {args.version}",
        "",
        f"1. Download `{apk}`"
        + (f" ({size})" if size else "")
        + " from the assets below.",
        "2. Open it on the phone and allow installs from this source when Android asks.",
        "3. The app keeps your saved spots and photos when it updates.",
        "",
        "If you already run an older release, the app offers this version on the next launch.",
        "",
        "## Verify the download",
        "",
        "```",
        f"SHA-256  {args.sha or '(not recorded for this build)'}",
        "```",
        "",
        "Check it before installing:",
        "",
        "```sh",
        f"sha256sum {apk}",
        "```",
        "",
        "Windows PowerShell:",
        "",
        "```powershell",
        f"Get-FileHash {apk} -Algorithm SHA256",
        "```",
        "",
        f"Full changelog: https://github.com/{REPO}/blob/main/CHANGELOG.md",
    ]
    print("\n".join(lines).strip() + "\n")


if __name__ == "__main__":
    main()
