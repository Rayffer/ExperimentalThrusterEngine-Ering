"""Build and validate independent Factorio mod archives (Python 3.9+)."""
import argparse
import json
from pathlib import Path
import re
import zipfile

ROOT = Path(__file__).resolve().parent
FAMILIES = ('vulcanus','fulgora','gleba','aquilo','afterburner','adaptive-combustion','thermal-overdrive','bioelectromagnetic-cruise','superconductive-acceleration','propellant-recovery')


def build(kind, output):
    source = ROOT / kind
    info = json.loads((source / 'info.json').read_text(encoding='utf-8-sig'))
    name, version = info['name'], info['version']
    assert re.fullmatch(r'[A-Za-z0-9_-]+', name)
    assert re.fullmatch(r'\d+\.\d+\.\d+', version)
    prefix = f'{name}_{version}'
    if kind == 'assets':
        models = (*FAMILIES, *(f'{x}-r3' for x in FAMILIES), 'resonance-r3')
        atlas = source / 'graphics/thruster-appearance/complete'
        for suffix, families in [('light', models), ('overlay', (*FAMILIES, 'resonance-r3'))]:
            for model in families:
                for part in (1, 2):
                    if not (atlas / f'{model}-{suffix}-{part}.png').is_file():
                        raise FileNotFoundError(f'Missing generated atlas: {model}-{suffix}-{part}.png')
    if output == source or source in output.parents:
        raise ValueError('Output must not be inside the package source')
    files = sorted(source.rglob('*'))
    if any(p.is_symlink() for p in files):
        raise ValueError('Symlinks are not supported in a package')
    entries = {f'{prefix}/{p.relative_to(source).as_posix()}': p for p in files if p.is_file()}
    output.mkdir(parents=True, exist_ok=True)
    destination = output / f'{prefix}.zip'
    temporary = output / f'.{prefix}.tmp'
    try:
        with zipfile.ZipFile(temporary, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            for arc, path in entries.items():
                z.write(path, arc)
        with zipfile.ZipFile(temporary) as z:
            assert set(z.namelist()) == set(entries) and len(z.namelist()) == len(entries)
            assert json.loads(z.read(f'{prefix}/info.json')) == info
            bad = z.testzip()
            if bad is not None:
                raise ValueError(f'Corrupt member: {bad}')
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)
    print(f'{destination}: {destination.stat().st_size/1048576:.2f} MiB, {len(entries)} entries verified', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--only', choices=('mod', 'assets'))
    parser.add_argument('--output', type=Path, default=ROOT / 'dist')
    args = parser.parse_args()
    for kind in (args.only,) if args.only else ('assets', 'mod'):
        build(kind, args.output.resolve())
