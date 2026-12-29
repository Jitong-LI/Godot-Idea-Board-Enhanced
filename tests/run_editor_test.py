"""Run real editor checks against a fresh copy, without modifying the user's boards."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("godot", nargs="?", default="godot")
parser.add_argument("--gui", action="store_true", help="Also exercise the rendered editor's scene-save path")
args_cli = parser.parse_args()
GODOT = args_cli.godot


def run(project, success, *args):
    result = subprocess.run(
        [GODOT, "--single-window" if args_cli.gui else "--headless", "--path", str(project), *args],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60,
        env={**os.environ, "HOME": str(project.parent / "home")},
    )
    # Sandboxed macOS can log a platform CA lookup error even in an offline run.
    errors = [line for line in result.stdout.splitlines() if "ERROR:" in line]
    errors = [line for line in errors if 'Condition "ret != noErr" is true' not in line]
    if result.returncode or errors or success not in result.stdout:
        print(result.stdout)
        return False
    for line in result.stdout.splitlines():
        if line.startswith(("PASS ", success, "ERROR:", "WARNING:")):
            print(line)
    return True


def run_suite(tmp, script, success):
    project = Path(tmp) / "project"
    project.mkdir()
    for folder in ("addons", "examples"):
        shutil.copytree(ROOT / folder, project / folder, ignore=shutil.ignore_patterns("*.import", "*.translation"))
    for name in ("icon.svg", "project.godot", "node_2d.tscn", "hoge.json"):
        shutil.copy2(ROOT / name, project / name)
    cfg = project / "project.godot"
    cfg.write_text(cfg.read_text().replace(
        'plugin.cfg")', 'plugin.cfg", "res://addons/check/plugin.cfg")'
    ))
    check = project / "addons/check"
    check.mkdir()
    (check / "plugin.cfg").write_text(
        '[plugin]\nname="Board test"\ndescription=""\nauthor="test"\nversion="1"\nscript="test.gd"\n'
    )
    shutil.copy2(ROOT / "tests" / script, check / "test.gd")
    (project / "third.tscn").write_text('[gd_scene format=3]\n[node name="Third" type="Node3D"]\n')
    if script == "test_board_saves.gd":
        boards = project / "examples/lantern_run/boards"
        shutil.copy2(boards / "Lantern Run.json", boards / "Spare.json")
        (boards / "Unrelated.json").write_text('{"score":7}')
    return run(project, success, "--editor", "--quit-after", "1800")


failed = False
for test_script, success_message in [
    ("test_board_search.gd", "Board search passed"),
    ("test_board_saves.gd", "Board saves passed"),
]:
    with tempfile.TemporaryDirectory(prefix="idea-board-") as tmp:
        if not run_suite(tmp, test_script, success_message):
            failed = True

if failed:
    raise SystemExit(1)
