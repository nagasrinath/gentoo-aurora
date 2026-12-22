# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# speakerguardd's packaging/upgrade, at the aurora-speaker-upgrade pin (the
# same commit as speakerguardd-v2's).
AURORA_PIN=aurora-speaker-upgrade
AURORA_REPO=speakerguardd
AURORA_COMMIT=8fda6b077471fb1fe02e2220e36f876709d23da2
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora python-single-r1 systemd

DESCRIPTION="Move the speakers to speakerguardd v2 with this Mac's own tuning"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"
IUSE="test"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"
RESTRICT="!test? ( test )"

# lzfse reads the LZFSE-compressed restore images the Mac's tuning comes
# from when it is not on the machine yet (alarm-aurora's optdepends).
RDEPEND="
	${PYTHON_DEPS}
	$(python_gen_cond_dep 'dev-python/cryptography[${PYTHON_USEDEP}]')
	app-arch/lzfse
	media-sound/alsa-utils
	sys-apps/systemd
	sys-apps/util-linux
"
BDEPEND="
	test? ( ${RDEPEND} )
"

src_test() {
	"${EPYTHON}" -I -m unittest discover -s packaging/upgrade/tests || die
}

src_compile() {
	:
}

src_install() {
	emake -C packaging/upgrade install DESTDIR="${D}" PREFIX="${EPREFIX}/usr" \
		UNITDIR="$(systemd_get_systemunitdir)"
	# speakerguardd-v2 installs its helpers in the directory the tool tries
	# first.
	grep -q '^LIBEXEC = ("/usr/libexec/speakerguardd-v2",' \
		"${ED}"/usr/lib/aurora-speaker-upgrade/aurora_speaker_upgrade/upgrade.py ||
		die "aurora-speaker-upgrade no longer looks in /usr/libexec/speakerguardd-v2 first"
	python_fix_shebang "${ED}"/usr/bin/aurora-speaker-upgrade
	python_optimize "${ED}"/usr/lib/aurora-speaker-upgrade
	dodoc packaging/upgrade/README.md
	# Enabled on fresh installations, as alarm-aurora's, fedora-aurora's and
	# debian-aurora's packages enable it (aurora-boot's presets name it too).
	(
		insinto /usr/lib/systemd/system-preset
		newins - 90-aurora-speaker-upgrade.preset <<<"enable aurora-speaker-upgrade.service"
	)
}

pkg_postinst() {
	# At boot it moves a Mac whose own tuning passes the silent self-check to
	# speakerguardd v2, the only speaker protection (aurora-boot's
	# 85-aurora-enable.preset). Not started here: the switch happens at the
	# next boot.
	aurora_apply_presets aurora-speaker-upgrade.service
}
