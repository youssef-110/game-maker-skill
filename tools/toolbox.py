"""The outside tools of this skill: what is installed, and getting what is missing.
  python toolbox.py                 what is here and what is not
  python toolbox.py get NAME ...    download, check against the pinned sha256, unpack (never twice)
  python toolbox.py path NAME       where it is
Everything goes to ~/game-tools (or $GAME_TOOLS), nothing into a game. Versions are pinned in toolbox.json."""
import hashlib, json, os, shutil, subprocess, sys, urllib.request, zipfile
from pathlib import Path

HOME = Path(os.environ.get('GAME_TOOLS', Path.home() / 'game-tools'))
TOOLS = json.loads(Path(__file__).with_name('toolbox.json').read_text(encoding='utf8'))


def place(name): return HOME / TOOLS[name]['at']


def here(name):
    t = TOOLS[name]
    if 'files' in t: return all((HOME / f['to']).is_file() and (HOME / f['to']).stat().st_size == f['size'] for f in t['files'])
    return (place(name) / t.get('proof', '')).exists()


def fetch(url, to, sha):
    to.parent.mkdir(parents=True, exist_ok=True); part = to.with_name(to.name + '.part')
    if not to.exists():
        subprocess.run(['curl', '-fL', '--retry', '5', '-C', '-', '-sS', '-o', str(part), url], check=True); file = part
    else: file = to
    with open(file, 'rb') as f: got = hashlib.file_digest(f, 'sha256').hexdigest()
    if got != sha: file.unlink(); sys.exit(f'{to.name}: checksum is wrong, file thrown away ({got})')
    if file is part: part.replace(to)


def get(name):
    t = TOOLS[name]
    if here(name): print(name, 'is already here'); return
    for need in t.get('needs', []): get(need)
    room = shutil.disk_usage(HOME.parent if not HOME.exists() else HOME).free / 1e9
    if room < t['gb'] + 15: sys.exit(f"{name} needs {t['gb']} GB and only {room:.0f} GB are free: ask the user first")
    print(f"getting {name} ({t['gb']} GB) ...", flush=True); at = place(name)
    if 'repo' in t:
        at.parent.mkdir(parents=True, exist_ok=True)
        if not at.exists(): subprocess.run(['git', 'clone', '-q', '--no-checkout', t['repo'], str(at)], check=True)
        subprocess.run(['git', '-C', str(at), 'checkout', '-q', t['commit']], check=True)
    elif 'npm' in t:
        at.mkdir(parents=True, exist_ok=True); (at / 'package.json').write_text(json.dumps({'private': True, 'type': 'module', 'dependencies': t['npm']}, indent=1))
        subprocess.run([shutil.which('npm'), 'install', '--ignore-scripts', '--no-audit', '--no-fund', '--silent'], cwd=at, check=True)
    elif 'files' in t:
        for f in t['files']: fetch(f['url'], HOME / f['to'], f['sha256'])
    else:
        if at.exists(): sys.exit(f'{at} is there but not complete: look what is in it, move it away, then try again')
        file = HOME / 'dl' / t['url'].rsplit('/', 1)[1]; fetch(t['url'], file, t['sha256'])
        new = at.with_name(at.name + '.part'); shutil.rmtree(new, ignore_errors=True); new.mkdir(parents=True)
        if file.suffix == '.zip': zipfile.ZipFile(file).extractall(new)
        elif file.suffix == '.7z': subprocess.run([r'C:\Windows\System32\tar.exe' if os.name == 'nt' else '7z', *(['-xf', str(file), '-C', str(new)] if os.name == 'nt' else ['x', f'-o{new}', str(file)])], check=True)
        else: shutil.copy(file, new)
        new.rename(at); file.unlink()
    if not here(name): sys.exit(f'{name}: unpacked, but {t.get("proof")} is missing')
    print(name, 'ready:', at)


if __name__ == '__main__':
    todo = sys.argv[1:]
    if not todo:
        for n, t in TOOLS.items(): print(f"{'yes ' if here(n) else 'NO  '}{n:16}{t['gb']:5} GB  {t['for']}")
    elif todo[0] == 'path': print(place(todo[1]))
    elif todo[0] == 'get' and todo[1:] and all(n in TOOLS for n in todo[1:]):
        for n in todo[1:]: get(n)
    else: sys.exit(__doc__)
