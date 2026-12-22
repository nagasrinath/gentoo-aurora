# SPDX-License-Identifier: MIT
"""Unit tests of the repository's scripts and of the Gentoo Stage 2 adapter."""
import importlib.util
import os
from pathlib import Path
import shutil
import tempfile
import textwrap
import unittest

ROOT = Path(__file__).resolve().parent.parent


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, ROOT / path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


fetch_base = load('fetch_base', 'scripts/fetch-base.py')
cargo_crates = load('cargo_crates', 'scripts/cargo-crates.py')
check_overlay = load('check_overlay', 'scripts/check-overlay.py')
check_basics = load('check_basics', 'scripts/check-basics.py')

DIGESTS = textwrap.dedent('''\
    -----BEGIN PGP SIGNED MESSAGE-----
    Hash: SHA256

    # BLAKE2B HASH
    {b2}  stage3-arm64-systemd-20261220T234601Z.tar.xz
    # SHA512 HASH
    {sha}  stage3-arm64-systemd-20261220T234601Z.tar.xz
    # BLAKE2B HASH
    {b2}  stage3-arm64-systemd-20261220T234601Z.tar.xz.CONTENTS.gz
    # SHA512 HASH
    {other}  stage3-arm64-systemd-20261220T234601Z.tar.xz.CONTENTS.gz
    ''').format(b2='b' * 128, sha='a' * 128, other='c' * 128)


class FetchBaseTests(unittest.TestCase):
    def test_the_signed_digest_of_the_archive_is_found(self):
        self.assertEqual(fetch_base.digests_sha512(DIGESTS, 'stage3-arm64-systemd-20261220T234601Z.tar.xz'),
                         'a' * 128)

    def test_a_digest_of_another_file_is_not_taken(self):
        with self.assertRaises(fetch_base.VerificationError):
            fetch_base.digests_sha512(DIGESTS, 'stage3-arm64-desktop-systemd-20261220T234601Z.tar.xz')

    def test_only_a_good_signature_by_the_pinned_primary_key_counts(self):
        primary = '13EBBDBEDE7A12775DFDB1BABB572E0E2D182910'
        status = ('[GNUPG:] GOODSIG 2C44695DB9F6043D Gentoo Linux Release Engineering\n'
                  '[GNUPG:] VALIDSIG 534E4209AB49EEE1C19D96162C44695DB9F6043D 2026-12-21 0 0 4 0 1 10 01 '
                  f'{primary}\n')
        self.assertTrue(fetch_base.signed_by(status, primary))
        self.assertFalse(fetch_base.signed_by(status, 'DCD05B71EAB94199527F44ACDB6B8C1F96D8BF6D'))
        self.assertFalse(fetch_base.signed_by(status.replace('GOODSIG', 'BADSIG'), primary))

    def test_images_base_pins_every_profile(self):
        import json
        base = json.loads((ROOT / 'images/base.json').read_text())
        for profile in fetch_base.PROFILES:
            variant = base['stage3']['profiles'][profile]
            self.assertRegex(base['stage3']['variants'][variant]['sha512'], r'^[0-9a-f]{128}$')
            self.assertIn(base['stage3']['release'], base['stage3']['variants'][variant]['file'])
        self.assertRegex(base['snapshot']['sha512'], r'^[0-9a-f]{128}$')


LOCK = textwrap.dedent('''\
    version = 4

    [[package]]
    name = "rust"
    version = "0.1.0"

    [[package]]
    name = "sha2"
    version = "0.10.9"
    source = "registry+https://github.com/rust-lang/crates.io-index"

    [[package]]
    name = "fatfs"
    version = "0.4.0"
    source = "git+https://github.com/aurora-silicon/fatfs?rev=7d505fbfa37a945af5549517f47c1d2e87a8333e#7d505fbfa37a945af5549517f47c1d2e87a8333e"
    ''')


class CargoCratesTests(unittest.TestCase):
    def test_registry_and_git_crates(self):
        registry, git = cargo_crates.lock_crates(LOCK)
        self.assertEqual(registry, {'sha2@0.10.9'})
        self.assertEqual(git, {'fatfs': ('https://github.com/aurora-silicon/fatfs',
                                         '7d505fbfa37a945af5549517f47c1d2e87a8333e')})
        rendered = cargo_crates.render(registry, git)
        self.assertIn('\tsha2@0.10.9\n', rendered)
        self.assertIn("[fatfs]='https://github.com/aurora-silicon/fatfs;7d505fbfa37a945af5549517f47c1d2e87a8333e;"
                      "fatfs-%commit%'", rendered)

    def test_an_unknown_source_is_refused(self):
        with self.assertRaises(ValueError):
            cargo_crates.lock_crates(LOCK.replace('registry+https://github.com/rust-lang/crates.io-index',
                                                  'sparse+https://example.org/index/'))


class CheckOverlayTests(unittest.TestCase):
    SOURCES = {'aura': {'repository': 'https://github.com/aurora-silicon/aura', 'commit': '1' * 40,
                        'version': '1.0.0b23.1',
                        'extra_sources': {'aura-stage1': {'commit': '2' * 40}}}}

    def test_matching_pins_pass(self):
        values = {'AURORA_PIN': 'aura', 'AURORA_REPO': 'aura', 'AURORA_COMMIT': '1' * 40,
                  'STAGE1_COMMIT': '2' * 40, 'AURA_VERSION_TAG': '1.0.0b23.1'}
        self.assertEqual(check_overlay.check_pins('sys-boot/aura/aura.ebuild', values, self.SOURCES), [])

    def test_a_commit_or_extra_pin_that_differs_fails(self):
        values = {'AURORA_PIN': 'aura', 'AURORA_REPO': 'aura', 'AURORA_COMMIT': '3' * 40,
                  'STAGE1_COMMIT': '4' * 40}
        problems = check_overlay.check_pins('aura.ebuild', values, self.SOURCES)
        self.assertEqual(len(problems), 2, problems)

    def test_an_unknown_pin_fails(self):
        self.assertTrue(check_overlay.check_pins('x.ebuild', {'AURORA_PIN': 'nope'}, self.SOURCES))

    def test_ebuild_assignments_are_read_indented_too(self):
        values = check_overlay.ebuild_variables('EAPI=8\nif true; then\n\tKEYWORDS="arm64"\nfi\nX=$(y)\n')
        self.assertEqual(values['EAPI'], '8')
        self.assertEqual(values['KEYWORDS'], 'arm64')

    def test_profile_atoms(self):
        for atom in ('media-libs/mesa::gentoo', 'sys-apps/systemd', '>=net-libs/gnutls-3.8', '-sys-apps/foo',
                     'games-util/gamemode', '=dev-lang/rust-1.99*'):
            self.assertRegex(atom, check_overlay.ATOM)
        for atom in ('mesa', 'media-libs/', 'media libs/mesa'):
            self.assertNotRegex(atom, check_overlay.ATOM)

    def test_this_repository(self):
        self.assertEqual(check_overlay.check_repository(ROOT), [])


class CheckBasicsPortageTests(unittest.TestCase):
    def setUp(self):
        self.directory = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.directory)
        self.write('etc/portage/binrepos.conf/aurora.conf',
                   '[aurora]\npriority = 10\nsync-uri = https://aurorasilicon.org/gentoo-aurora/testing/arm64\n'
                   'verify-signature = true\n')
        self.write('etc/portage/binrepos.conf/gentoobinhost.conf',
                   '[gentoobinhost]\nsync-uri = https://distfiles.gentoo.org/releases/arm64/binpackages/23.0/arm64\n')
        self.write('etc/portage/make.conf', 'FEATURES="getbinpkg binpkg-request-signature"\n')
        self.write('etc/portage/repos.conf/aurora.conf',
                   '[aurora]\nlocation = /var/db/repos/aurora\nsync-type = git\n'
                   'sync-uri = https://github.com/aurora-silicon/gentoo-aurora.git\n')
        (self.directory / 'var/db/repos/aurora/.git').mkdir(parents=True)
        self.write('var/db/repos/aurora/profiles/aurora/base/package.mask', 'media-libs/mesa::gentoo\n')
        self.write('etc/default/grub', 'for c in /etc/default/grub.d/*.cfg; do . "$c"; done\n')
        os.symlink('../../var/db/repos/aurora/profiles/aurora/kde', self.directory / 'etc/portage/make.profile')
        self.root = check_basics.Root(self.directory)

    def write(self, name, text):
        path = self.directory / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def test_an_image_that_follows_its_channel_passes(self):
        self.assertIsNone(check_basics.check_portage(self.root, 'kde'))

    def test_failures(self):
        cases = {
            'feed': ('etc/portage/binrepos.conf/aurora.conf',
                     '[aurora]\nsync-uri = http://127.0.0.1:8000\nverify-signature = true\n'),
            'unsigned': ('etc/portage/binrepos.conf/aurora.conf',
                         '[aurora]\nsync-uri = https://aurorasilicon.org/gentoo-aurora/testing/arm64\n'),
            'signatures off': ('etc/portage/make.conf',
                               'FEATURES="getbinpkg binpkg-request-signature"\nFEATURES="${FEATURES} -binpkg-request-signature"\n'),
            'no git': ('etc/portage/repos.conf/aurora.conf', '[aurora]\nlocation = /var/db/repos/aurora\n'),
            'mesa': ('var/db/repos/aurora/profiles/aurora/base/package.mask', 'sys-apps/asahi-scripts\n'),
            'grub.d': ('etc/default/grub', 'GRUB_TIMEOUT=5\n'),
            'leftover package': ('var/cache/binpkgs/sys-apps/foo/foo-1-1.gpkg.tar', 'x'),
            'leftover source': ('var/cache/distfiles/foo-1.tar.gz', 'x'),
        }
        for name, (path, text) in cases.items():
            with self.subTest(name):
                original = (self.directory / path).read_text() if (self.directory / path).exists() else None
                self.write(path, text)
                self.assertIsNotNone(check_basics.check_portage(self.root, 'kde'))
                if original is None:
                    (self.directory / path).unlink()
                else:
                    self.write(path, original)

    def test_the_profile_must_be_the_desktops(self):
        self.assertIn('aurora:aurora/gnome', check_basics.check_portage(self.root, 'gnome'))

    def test_locale_and_ssh_use_gentoos_names(self):
        self.write('etc/locale.conf', 'LANG=en_US.UTF-8\n')
        self.write('usr/lib/locale/locale-archive', 'xx en_US.utf8\0 yy')
        self.assertIsNone(check_basics.check_locale(self.root))
        self.write('etc/env.d/02locale', 'LANG="C"\n')
        self.assertIsNotNone(check_basics.check_locale(self.root))
        wants = self.directory / 'etc/systemd/system/sockets.target.wants'
        wants.mkdir(parents=True)
        self.assertIsNone(check_basics.check_ssh(self.root))
        os.symlink('/usr/lib/systemd/system/sshd.socket', wants / 'sshd.socket')
        self.assertIn('sshd.socket', check_basics.check_ssh(self.root))


class BootchainGentooTests(unittest.TestCase):
    def test_apts_command_becomes_portages(self):
        # bootchain_gentoo.py loads bootchain_debian.py beside it; only its
        # rewrite of the refusal is Gentoo's own, so it is tested alone.
        source = (ROOT / 'sys-boot/update-aura/files/bootchain_gentoo.py').read_text()
        namespace = {}
        exec(source.split('class GentooUpdate')[0].split('_spec = ')[0] +
             source[source.index('# bootchain_debian.py'):source.index('class GentooUpdate')], namespace)
        message = ("Stage 2 is kept: remove the older kernel with "
                   "`sudo apt remove $(dpkg-query -S '/boot/vmlinuz-6.19.0-asahi' | cut -d: -f1)` and retry")
        self.assertEqual(namespace['portage_refusal'](message),
                         "Stage 2 is kept: remove the older kernel with "
                         "`sudo emerge --ask --unmerge $(qfile -qCv '/boot/vmlinuz-6.19.0-asahi')` and retry")
        self.assertIsNone(namespace['portage_refusal']('something else'))


if __name__ == '__main__':
    unittest.main()
