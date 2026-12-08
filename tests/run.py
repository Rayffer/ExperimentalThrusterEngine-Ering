"""Run independent Lua suites and localisation from any working directory."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
mod = root / "mod"
tests = root / "tests"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--lua', default=os.environ.get('LUA'), help='Lua 5.2+ interpreter (or texlua)')
args = parser.parse_args()
lua = args.lua or next((p for name in ('lua5.2', 'lua5.3', 'lua5.4', 'lua', 'texlua') if (p := shutil.which(name))), None)
if not lua:
    parser.error('Lua 5.2+ or texlua is required; set --lua or LUA')

def run(cmd):
    print('>', ' '.join(map(str, cmd)), flush=True)
    subprocess.run(cmd, cwd=mod, check=True)

sources = sorted(str(path) for directory in (mod, tests) for path in directory.rglob('*.lua'))
# Compile without executing Factorio-dependent source files.
with tempfile.TemporaryDirectory() as tmp:
    compile_script = Path(tmp) / 'compile.lua'
    compile_script.write_text("for i=1,#arg do assert(loadfile(arg[i])) end\nprint('PASS: compiled '..#arg..' Lua files')\n", encoding='utf-8')
    run([lua, str(compile_script), *sources])
for test in sorted(tests.glob('*.lua')):
    run([lua, str(test)])
run([sys.executable, str(tests / 'localisation.py')])
run([sys.executable, str(tests / 'appearance-pilot.py')])
run([sys.executable, str(tests / 'synergy-emission.py')])
print('PASS: all suites', flush=True)
