"""Run Godot integration checks, failing on script errors even if Godot exits 0."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--godot', default=os.environ.get('GODOT_PATH'))
    args = parser.parse_args()
    executable = args.godot or shutil.which('godot') or shutil.which('godot4')
    if not executable:
        for candidate in [Path('/Applications/Godot.app/Contents/MacOS/Godot'),
                          Path.home() / 'Desktop/Godot.app/Contents/MacOS/Godot']:
            if candidate.exists():
                executable = str(candidate)
                break
    if not executable:
        parser.error('Set --godot or GODOT_PATH to the Godot 4.7 executable.')
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix='pubmatch-tests-') as temporary:
        for arguments in [['--editor', '--quit'], ['res://tests/mvp_flow_tests.tscn']]:
            result = subprocess.run([executable, '--headless', '--path', str(root),
                                     '--log-file', str(Path(temporary) / 'godot.log'), *arguments],
                                    cwd=root, capture_output=True, text=True, timeout=60)
            output = result.stdout + result.stderr
            print(output)
            if result.returncode or 'SCRIPT ERROR:' in output or 'ERROR:' in output:
                return 1
            if '--editor' not in arguments and 'failures: 0' not in output:
                return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
