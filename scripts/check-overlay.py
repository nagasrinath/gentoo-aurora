#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Check that the overlay builds exactly what sources.json pins.

    scripts/check-overlay.py [REPOSITORY]

pkgcheck checks ebuilds as Gentoo does; this checks what is Aurora's own:

  pins       every ebuild's AURORA_PIN names a sources.json entry, and its
             AURORA_REPO and AURORA_COMMIT are that entry's repository and
             commit; extra pins (aura's Stage 1, the kernel's apfs) match
             the entry's extra_sources
  packaging  AURORA_PACKAGING_COMMIT is the debian-aurora pin
  commits    every other commit an ebuild names (FOO_COMMIT=<40 hex>) is one
             sources.json pins, top level or extra source
  layout     every package has metadata.xml, EAPI 8 and a KEYWORDS line;
             profiles/categories lists every category
  profiles   every line of the Aurora profiles' package files is an atom
             (with ::repository where the file allows it), so pkgcore's
             refusal of repository atoms cannot hide a typo
"""
import json
from pathlib import Path
import re
import sys

ASSIGNMENT = re.compile(r'^\s*([A-Z][A-Z0-9_]*)=(?:"([^"]*)"|\'([^\']*)\'|(\S*))\s*$', re.M)
ATOM = re.compile(r'^-?(?:[<>]=?|[=~])?[A-Za-z0-9+_.-]+/[A-Za-z0-9+_.*-]+(?:-[0-9][0-9a-z._-]*\*?)?'
                  r'(?::[A-Za-z0-9+_.-]+(?:/[A-Za-z0-9+_.-]+)?)?(?:::[A-Za-z0-9_-]+)?$')
PACKAGE_FILES = ('package.mask', 'package.use', 'package.accept_keywords', 'package.use.force',
                 'package.use.mask', 'package.unmask')


def ebuild_variables(text):
    """Plain global assignments of an ebuild (quoted or bare, without expansions)."""
    values = {}
    for match in ASSIGNMENT.finditer(text):
        values[match[1]] = next(value for value in match.groups()[1:] if value is not None)
    return values


def repository_name(url):
    return url.rstrip('/').removesuffix('.git').rsplit('/', 1)[1]


def check_pins(ebuild, values, sources):
    problems = []
    pin = values.get('AURORA_PIN')
    if pin is None:
        if 'AURORA_COMMIT' in values:
            problems.append(f'{ebuild}: AURORA_COMMIT without AURORA_PIN')
        return problems
    entry = sources.get(pin)
    if entry is None:
        return [f'{ebuild}: AURORA_PIN={pin} is not in sources.json']
    if values.get('AURORA_COMMIT') != entry.get('commit'):
        problems.append(f"{ebuild}: AURORA_COMMIT={values.get('AURORA_COMMIT')} but {pin} pins {entry.get('commit')}")
    if values.get('AURORA_REPO') != repository_name(entry['repository']):
        problems.append(f"{ebuild}: AURORA_REPO={values.get('AURORA_REPO')} but {pin} is {entry['repository']}")
    extras = entry.get('extra_sources', {})
    checks = {
        'APFS_COMMIT': extras.get('apfs', {}).get('commit'),
        'STAGE1_COMMIT': extras.get('aura-stage1', {}).get('commit'),
        'STAGE1_TAG': (extras.get('aura-stage1-release', {}).get('release_tag') or '').removeprefix('v') or None,
        'AURA_VERSION_TAG': entry.get('version') if pin == 'aura' else None,
    }
    files = extras.get('aura-stage1-release', {}).get('files', {})
    checks['STAGE1_RAW_SHA256'] = files.get('aura-raw.bin', {}).get('sha256')
    checks['STAGE1_MACHO_SHA256'] = files.get('aura.macho', {}).get('sha256')
    checks['STAGE1_BOOT_MACHO_SHA256'] = files.get('aura-boot.macho', {}).get('sha256')
    for name, wanted in checks.items():
        if name in values and values[name] != wanted:
            problems.append(f'{ebuild}: {name}={values[name]} but sources.json says {wanted}')
    return problems


def pinned_commits(sources):
    commits = set()
    for entry in sources.values():
        if entry.get('commit'):
            commits.add(entry['commit'])
        for extra in entry.get('extra_sources', {}).values():
            if extra.get('commit'):
                commits.add(extra['commit'])
    return commits


def check_repository(repository):
    repository = Path(repository)
    sources = json.loads((repository / 'sources.json').read_text())
    packaging = sources['debian-aurora']['commit']
    commits = pinned_commits(sources)
    problems = []
    categories = set((repository / 'profiles/categories').read_text().split())
    for ebuild in sorted(repository.glob('*/*/*.ebuild')):
        relative = ebuild.relative_to(repository)
        text = ebuild.read_text()
        values = ebuild_variables(text)
        problems += check_pins(relative, values, sources)
        if 'AURORA_PACKAGING_COMMIT' in values and values['AURORA_PACKAGING_COMMIT'] != packaging:
            problems.append(f"{relative}: AURORA_PACKAGING_COMMIT={values['AURORA_PACKAGING_COMMIT']} "
                            f'but debian-aurora is pinned at {packaging}')
        for name, value in values.items():
            if name.endswith('COMMIT') and re.fullmatch(r'[0-9a-f]{40}', value) and value not in commits:
                problems.append(f'{relative}: {name}={value} is not a commit sources.json pins')
        if values.get('EAPI') != '8':
            problems.append(f'{relative}: EAPI is {values.get("EAPI")}, not 8')
        if 'KEYWORDS' not in values:
            problems.append(f'{relative}: no KEYWORDS')
        if not (ebuild.parent / 'metadata.xml').is_file():
            problems.append(f'{relative.parent}: no metadata.xml')
        if relative.parts[0] not in categories:
            problems.append(f'{relative.parts[0]} is not in profiles/categories')
    for directory in sorted((repository / 'profiles/aurora').iterdir()):
        for name in PACKAGE_FILES:
            path = directory / name
            if not path.is_file():
                continue
            for number, line in enumerate(path.read_text().splitlines(), 1):
                line = line.split('#', 1)[0].strip()
                if line and not ATOM.match(line.split()[0]):
                    problems.append(f'{path.relative_to(repository)}:{number}: {line.split()[0]} is not an atom')
    return problems


def main(argv):
    repository = argv[1] if len(argv) > 1 else Path(__file__).resolve().parent.parent
    problems = check_repository(repository)
    for problem in problems:
        print(f'check-overlay: {problem}', file=sys.stderr)
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
