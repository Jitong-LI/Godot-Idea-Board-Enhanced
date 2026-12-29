"""Package an immutable Git tree. Use --ref INDEX to snapshot staged changes."""
import argparse
import configparser
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
PROJECT = "Godot-Idea-Board-Enhanced"
VERSION = "1.1.0-beta.1"
ADDON = "addons/godot-idea-board/"
DEMO = "examples/lantern_run/"
BOARD = DEMO + "boards/Lantern Run.json"
ROOT_FILES = {"LICENSE", "README.md", "project.godot", "hoge.json", "node_2d.tscn", "icon.svg"}


def git(*args, data=None):
    return subprocess.check_output(["git", *args], cwd=ROOT, input=data)


def include(name):
    path = PurePosixPath(name)
    if any(part.startswith(".") or part == "__pycache__" for part in path.parts):
        return False
    if name in ROOT_FILES or (len(path.parts) == 1 and path.suffix == ".md"):
        return True
    if name.startswith(ADDON + "savedata/"):
        return name in (ADDON + "savedata/help.json", ADDON + "savedata/help_ja.json")
    if name.startswith(DEMO + "boards/"):
        return name == BOARD
    if not name.startswith((ADDON, DEMO, "docs/", "tests/", "tools/")):
        return False
    return path.name in {"LICENSE", "url"} or path.suffix.lower() in {
        ".gd", ".cfg", ".tscn", ".tres", ".svg", ".afdesign", ".csv", ".py", ".md", ".png",
    }


def snapshot(ref):
    # git archive honors the Asset Library's export-ignore and drops the example.
    if Path(git("rev-parse", "--show-toplevel").decode().strip()).resolve() != ROOT:
        raise SystemExit("Run this script from a Git checkout of the project.")
    tree = git("write-tree") if ref == "INDEX" else git("rev-parse", "--verify", "--end-of-options", ref + "^{tree}")
    entries = {}
    for row in git("ls-tree", "-rz", tree.strip()).split(b"\0"):
        if not row:
            continue
        metadata, raw_name = row.split(b"\t", 1)
        mode, _, oid = metadata.split()
        name = raw_name.decode()
        if include(name):
            if mode not in (b"100644", b"100755") or "\\" in name or ":" in name:
                raise SystemExit(f"Invalid release entry {name!r}")
            entries[name] = oid
    batch = b"".join(oid + b"\n" for oid in entries.values())
    blobs = io.BytesIO(git("cat-file", "--batch", data=batch))
    files = {}
    for name, oid in entries.items():
        found, kind, size = blobs.readline().split()
        data = blobs.read(int(size))
        if found != oid or kind != b"blob" or blobs.read(1) != b"\n":
            raise SystemExit(f"Failed to read Git blob for {name}")
        if re.search(rb"(?:/(?:Users|home|private/tmp)/|[A-Za-z]:\\Users\\)[^/\\\s]+", data):
            raise SystemExit(f"Local path in {name}")
        files[name] = data
    return files


def validate(files):
    required = ROOT_FILES | {
        DEMO + "README.md", BOARD, "tests/run_editor_test.py", "tests/test_board_search.gd",
        "tests/test_lantern_run.gd", "tests/test_board_saves.gd", "tools/package_release.py",
    }
    required.update(ADDON + name for name in (
        "plugin.cfg", "plugin.gd", "sekkei_main.tscn", "board_search.gd", "board_search_bar.gd",
        "board_search_bar.tscn", "translation/translation.csv", "license/LICENSE",
        "license/markdownlabel/LICENSE", "license/project_map/LICENSE",
    ))
    missing = sorted(name for name in required if not files.get(name))
    if missing:
        raise SystemExit(f"Missing release files {missing}")
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.read_string(files[ADDON + "plugin.cfg"].decode())
    if cfg["plugin"]["version"].strip('"') != VERSION:
        raise SystemExit(f"Expected plugin version {VERSION}")
    project = files["project.godot"].decode()
    for setting in (f'run/main_scene="res://{DEMO}glow_pier.tscn"', f'directory_path="res://{DEMO}boards/"',
                    f'enabled=PackedStringArray("res://{ADDON}plugin.cfg")'):
        if setting not in project:
            raise SystemExit(f"Missing project setting {setting}")
    paths = {card["path"] for card in json.loads(files[BOARD])["data"] if card["node"] == "File"}
    expected = {"res://" + DEMO + name for name in ("glow_pier.tscn", "glass_canal.tscn", "lantern_run.gd")}
    if not expected <= paths or any(not p.startswith("res://") or not files.get(p[6:]) for p in paths):
        raise SystemExit("Missing or invalid Lantern Run board links")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", default="HEAD", help="Git revision, tree ID or INDEX (default HEAD)")
    parser.add_argument("--output", type=Path, default=ROOT / "build")
    args = parser.parse_args()
    files = snapshot(args.ref)
    validate(files)
    args.output.mkdir(parents=True, exist_ok=True)
    checksums = []
    for kind, prefix in (("Addon", ""), ("GameJam", PROJECT + "/")):
        target = args.output / f"{PROJECT}-v{VERSION}-{kind}.zip"
        with ZipFile(target, "w") as archive:
            for name in sorted(files):
                if kind == "Addon" and not name.startswith(ADDON):
                    continue
                info = ZipInfo(prefix + name)  # Fixed timestamp and permissions.
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                archive.writestr(info, files[name], compress_type=ZIP_DEFLATED, compresslevel=9)
        digest = hashlib.sha256(target.read_bytes()).hexdigest()
        checksums.append(f"{digest}  {target.name}\n")
    (args.output / "SHA256SUMS.txt").write_bytes("".join(checksums).encode("ascii"))
    print("".join(checksums), end="")


if __name__ == "__main__":
    main()
