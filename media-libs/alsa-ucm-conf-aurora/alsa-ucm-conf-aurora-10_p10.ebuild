# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PIN=alsa-ucm-conf-aurora
AURORA_REPO=alsa-ucm-conf-asahi
AURORA_COMMIT=f2be3f4cffc2069a9416e00cb4ce574a5e0ec3f6
inherit aurora

DESCRIPTION="ALSA UCM profiles for Apple Silicon Macs (Aurora)"

LICENSE="BSD"
SLOT="0"
KEYWORDS="arm64"

# Its profiles sit in conf.d beside Gentoo's alsa-ucm-conf, which loads them.
RDEPEND="media-libs/alsa-ucm-conf"

src_install() {
	# debian-aurora's checks of the profiles this pin must carry.
	grep -qF "cset \"name='Speaker Playback Mux' 'Secondary'\"" ucm2/conf.d/macaudio/cs42l84/HiFi-jack.conf ||
		die "cs42l84 HiFi-jack.conf does not park the speaker mux"
	local conf
	for conf in cs42l83/Headphones.conf cs42l84/Headphones.conf cs42l84/HiFi-jack.conf; do
		grep -qF 'Comment "External Headphones"' "ucm2/conf.d/macaudio/${conf}" ||
			die "${conf} lacks the External Headphones jack name"
	done
	[[ -s ucm2/conf.d/aop_audio/aop_audio.conf && -s ucm2/conf.d/aop_audio/mic/HiFi.conf ]] ||
		die "The AOP microphone profiles are missing"

	insinto /usr/share/alsa
	doins -r ucm2
	dodoc README.asahi README.J616s.md
}
