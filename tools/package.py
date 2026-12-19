"""Build the WoW Forever release ZIP from the addon's TOC and Lua files."""

import re
from hashlib import sha256
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
NAME = "TwidsGear"


def build():
    toc = ROOT / f"{NAME}.toc"
    lines = [line.strip() for line in toc.read_text(encoding="utf-8-sig").splitlines()]
    versions = [line.removeprefix("## Version: ") for line in lines if line.startswith("## Version: ")]
    if len(versions) != 1 or not re.fullmatch(r"\d+\.\d+\.\d+", versions[0]):
        raise ValueError("Expected one major.minor.patch version in the TOC")

    entries = [line for line in lines if line and not line.startswith("#")]
    if not entries or len(entries) != len(set(entries)):
        raise ValueError("Expected a non-empty list of unique Lua files")
    if any(not re.fullmatch(r"[A-Za-z0-9_]+\.lua", name) for name in entries):
        raise ValueError("The release supports top-level Lua files only")

    files = [toc, *(ROOT / name for name in entries)]
    if any(path.is_symlink() or not path.is_file() for path in files):
        raise ValueError("Each release file must be a regular file in the project root")

    output = ROOT / "dist" / f"{NAME}-{versions[0]}-forever.zip"
    output.parent.mkdir(exist_ok=True)
    with ZipFile(output, "w") as archive:
        for path in files:
            # ZipInfo's fixed timestamp keeps local file dates out of the release.
            entry = ZipInfo(f"{NAME}/{path.name}")
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, path.read_bytes(), compress_type=ZIP_DEFLATED)

    print(f"{sha256(output.read_bytes()).hexdigest()}  {output.name}")


if __name__ == "__main__":
    build()
