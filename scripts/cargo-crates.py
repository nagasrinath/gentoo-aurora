#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Print the CRATES and GIT_CRATES of an ebuild from Cargo.lock files.

    scripts/cargo-crates.py LOCK...

cargo.eclass fetches every crate a lock file names, so the build runs
without network, as Gentoo requires. Crates that several locks share are
listed once. A git dependency (aura's fatfs fork) becomes a GIT_CRATES entry
pinned to its locked commit.
"""
import re
import sys
import tomllib
from pathlib import Path

_GIT = re.compile(r'^git\+(https://github\.com/[^?#]+?)(?:\.git)?(?:\?[^#]*)?#([0-9a-f]{40})$')


def lock_crates(text):
    """(registry crates as name@version, git crates as {name: (url, commit)})."""
    registry, git = set(), {}
    for package in tomllib.loads(text).get('package', []):
        source = package.get('source')
        if source is None:
            continue  # a workspace member
        if source == 'registry+https://github.com/rust-lang/crates.io-index':
            registry.add(f"{package['name']}@{package['version']}")
        elif match := _GIT.match(source):
            git[package['name']] = (match[1], match[2])
        else:
            raise ValueError(f"{package['name']}: unsupported source {source}")
    return registry, git


def render(registry, git):
    lines = ['CRATES="']
    lines += [f'\t{crate}' for crate in sorted(registry)]
    lines.append('"')
    if git:
        lines += ['', 'declare -A GIT_CRATES=(']
        for name, (url, commit) in sorted(git.items()):
            directory = url.rstrip('/').rsplit('/', 1)[1]
            lines.append(f"\t[{name}]='{url};{commit};{directory}-%commit%'")
        lines.append(')')
    return '\n'.join(lines) + '\n'


def main(paths):
    registry, git = set(), {}
    for path in paths:
        crates, gits = lock_crates(Path(path).read_text())
        registry |= crates
        for name, value in gits.items():
            if git.setdefault(name, value) != value:
                raise ValueError(f'{name}: locks pin different git commits')
    sys.stdout.write(render(registry, git))


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])
