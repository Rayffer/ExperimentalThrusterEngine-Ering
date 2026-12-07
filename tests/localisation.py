"""Verify ETE's shipped EN/ES locales and all static Lua locale references."""
from pathlib import Path
import configparser
import re
root = Path(__file__).resolve().parents[1] / "mod"

def read_locale(language):
    parser = configparser.ConfigParser(interpolation=None, delimiters=('=',), strict=True)
    parser.optionxform = str
    path = root / 'locale' / language / 'ete.cfg'
    assert path.is_file(), f'Missing Factorio locale: {path}'
    parser.read(path, encoding='utf-8')
    return {f'{section}.{key}': value for section in parser.sections() for key,value in parser[section].items()}

en, es = (read_locale(lang) for lang in ('en','es-ES'))
assert not (root / 'locale' / 'es').exists(), 'Factorio requires es-ES for Spanish (Spain)'
assert en.keys() == es.keys(), (en.keys()-es.keys(), es.keys()-en.keys())
for key in en:
    assert en[key] and es[key], key
    assert sorted(re.findall(r'__\d+__', en[key])) == sorted(re.findall(r'__\d+__', es[key])), key
    assert sorted(re.findall(r'__CONTROL__[^_]+__', en[key])) == sorted(re.findall(r'__CONTROL__[^_]+__', es[key])), key
    if key.startswith('tips-and-tricks-item-name.'):
        assert '\\n' not in en[key] and '\\n' not in es[key], key
for path in root.rglob('*.lua'):
    if 'tests' in path.parts: continue
    for key in re.findall(r"[\"'](ete\.[a-z][a-z0-9-]+)[\"']", path.read_text()):
        if key.endswith('-'): continue # constructed keys checked below
        assert key in en, (path, key)
family_keys={'afterburner','adaptive-combustion','thermal-overdrive','bioelectromagnetic-cruise','superconductive-acceleration','propellant-recovery','vulcanus-combustion-liner','fulgora-induction-coil','gleba-bioadaptive-lattice','aquilo-cryogenic-regulator'}
expected={'ete.thruster-flavor-'+key+suffix for key in family_keys for suffix in ('','-r3')} | {'ete.thruster-flavor-resonance-r3'}
assert {key for key in en if key.startswith('ete.thruster-flavor-')} == expected
assert len({en[k] for k in expected})==len({es[k] for k in expected})==21
print(f'PASS: {len(en)} keys in each locale, placeholders, 21 unique descriptions per language')

# Check the actual tutorial IDs, not merely parity between translation files.
tip_ids = {'ete-engineering-guide-' + suffix for suffix in re.findall(r'^tip\("([a-z]+)"', (root / 'prototypes/tips-and-tricks.lua').read_text(), re.M)}
assert len(tip_ids) == 7
for section in ('tips-and-tricks-item-name', 'tips-and-tricks-item-description'):
    for tip in tip_ids:
        key = section + '.' + tip
        assert key in en and key in es and en[key] != es[key], key
category = 'tips-and-tricks-item-category-name.ete-engineering'
assert category in en and category in es and en[category] != es[category]
print('PASS: es-ES directory, seven translated tutorial titles and descriptions, category')
