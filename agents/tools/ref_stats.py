"""Report OBJ geometry counts from local files or ZIP members without extracting them."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys
from zipfile import BadZipFile, ZipFile
import zlib

# Bounds for small study models, not game-engine budgets.
MAX_OBJ = 16 * 1024 * 1024
MAX_ZIP = 64 * 1024 * 1024
MAX_FACES = 100_000
MAX_MEMBERS = 4096
MAX_FILES = 5000


def count_obj(data: bytes) -> tuple[int, int, int, int | None, int]:
    """Count v records, faces, triangle equivalents, unique index triples and materials."""
    if len(data) > MAX_OBJ:
        raise ValueError("OBJ exceeds 16 MiB")
    vertices = faces = triangles = max_index = 0
    triples: set[tuple[int, ...]] = set()
    materials: set[bytes] = set()
    current = b""
    for line in data.removeprefix(b"\xef\xbb\xbf").splitlines():
        fields = line.partition(b"#")[0].split()
        if not fields:
            continue
        if fields[0] == b"v":
            vertices += 1
        elif fields[0] == b"usemtl":
            current = b" ".join(fields[1:])
        elif fields[0] == b"f":
            if not 4 <= len(fields) <= 257 or faces >= MAX_FACES:
                raise ValueError("unsupported face size or count")
            ids = []
            for corner in fields[1:]:
                token = corner.partition(b"/")[0]
                if len(token) > 12 or not token.removeprefix(b"-").isdigit():
                    raise ValueError("invalid position index")
                idx = int(token)
                if idx < 0:
                    idx += vertices + 1
                if idx < 1:
                    raise ValueError("invalid position index")
                ids.append(idx)
            max_index = max(max_index, max(ids))
            faces += 1
            triangles += len(ids) - 2
            if len(ids) == 3:
                triples.add(tuple(sorted(ids)))
            if current:
                materials.add(current)
    if not faces or max_index > vertices:
        raise ValueError("missing faces or out-of-range position index")
    return vertices, faces, triangles, len(triples) if triangles == faces else None, len(materials)


def rows(path: Path, match: str):
    if path.suffix.lower() == ".obj":
        if match in str(path).casefold():
            with path.open("rb") as src:
                yield str(path), count_obj(src.read(MAX_OBJ + 1))
        return
    if path.stat().st_size > MAX_ZIP:
        raise ValueError("ZIP exceeds 64 MiB")
    with ZipFile(path) as archive:
        entries = archive.infolist()
        if len(entries) > MAX_MEMBERS:
            raise ValueError("too many ZIP members")
        total = found = 0
        for entry in entries:
            if entry.is_dir() or not entry.filename.lower().endswith(".obj"):
                continue
            found += 1
            label = f"{path}!{entry.filename}"
            if match not in label.casefold():
                continue
            total += entry.file_size
            if total > MAX_ZIP or entry.file_size > MAX_OBJ:
                raise ValueError("OBJ size limit exceeded")
            with archive.open(entry) as src:
                yield label, count_obj(src.read(MAX_OBJ + 1))
        if not found and match in str(path).casefold():
            raise ValueError("no OBJ member")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="study directory, ZIP or OBJ")
    parser.add_argument("--match", default="", help="case-insensitive path or member substring")
    args = parser.parse_args()
    root = args.source
    if not root.exists() or root.is_symlink():
        parser.error("supply an existing non-symlink path")
    candidates = root.rglob("*") if root.is_dir() else [root]
    paths = []
    for i, path in enumerate(candidates):
        if i >= MAX_FILES:
            parser.error("more than 5,000 entries, select a smaller folder")
        if path.suffix.lower() in {".obj", ".zip"} and not path.is_symlink() and path.is_file():
            paths.append(path)

    print("v\tfaces\ttris\ttriples\tmtls\tsource")
    ok = failed = 0
    for path in sorted(paths):
        try:
            for label, counts in rows(path, args.match.casefold()):
                print(*("-" if x is None else x for x in counts), json.dumps(label), sep="\t")
                ok += 1
        except (OSError, BadZipFile, ValueError, EOFError, RuntimeError, zlib.error) as exc:
            reason = str(exc) if isinstance(exc, ValueError) else type(exc).__name__
            print("Skipped", json.dumps(str(path)), json.dumps(reason), file=sys.stderr)
            failed += 1
    if not ok:
        print("No matching OBJ counted.", file=sys.stderr)
    return 0 if ok and not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
