# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PIN=aurora-audio
AURORA_REPO=asahi-audio
AURORA_COMMIT=d7bc2c239e20653d3dbcace1bc18f805ee044104
AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora python-single-r1

DESCRIPTION="PipeWire and WirePlumber DSP profiles for Apple Silicon Macs (Aurora)"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"

# The microphone chains run the LV2 filter-graph plugin with Triforce and
# LSP; realtime scheduling for PipeWire and the speaker graph comes from
# rtkit. speakerguardd v2 and aurora-speaker-upgrade are the speaker
# protection: aurora-audio and speakerguardd-v2 need each other, as on the
# other distributions.
RDEPEND="
	${PYTHON_DEPS}
	media-libs/alsa-ucm-conf-aurora
	media-libs/bankstown-lv2
	media-libs/lsp-plugins[lv2]
	media-libs/triforce-lv2
	>=media-sound/alsa-utils-1.2.16-r100
	media-video/pipewire[lv2,sound-server]
	>=media-video/wireplumber-0.5.16
	sys-auth/rtkit
"
PDEPEND="
	>=media-sound/aurora-speaker-upgrade-0.1_p6
	>=media-sound/speakerguardd-v2-1.0.0_alpha2_p4
"

AURORA_DEBIAN="${AURORA_PACKAGING}/packages/aurora-audio/debian"

src_prepare() {
	# speakerguardd v2 is the only speaker stack: no Asahi speaker graph,
	# speaker FIR, raw speaker rule or volume lock is installed, on any Mac.
	# The speakersafetyd opt-out (debian-aurora's aurora-audio-legacy-speakers)
	# has no Gentoo package: aurora-speaker-stack select speakersafetyd
	# refuses here, and the speakers stay with speakerguardd v2.
	eapply "${AURORA_DEBIAN}"/0001-install-no-speaker-graphs.patch
	default
}

src_compile() {
	emake -j1
}

src_install() {
	emake -j1 install DESTDIR="${D}" PREFIX="${EPREFIX}/usr"
	dobin "${AURORA_DEBIAN}"/aurora-speaker-stack
	python_fix_shebang "${ED}"/usr/bin/aurora-speaker-stack
	doman "${AURORA_DEBIAN}"/aurora-speaker-stack.8
	# MCA speaker PCMs and the J616's wake on period interrupts: a clock slew
	# no longer re-prepares the speaker sink.
	insinto /usr/share/wireplumber/wireplumber.conf.d
	doins "${AURORA_DEBIAN}"/99-aurora-speaker-irq.conf
	dodoc README.md README.J616s.md README.J700.md

	# debian-aurora's checks of the installed tree.
	local share="${ED}/usr/share" conf
	conf="${share}/wireplumber/wireplumber.conf.d/99-asahi.conf"
	[[ -z $(find "${share}/asahi-audio" \( -name 'graph*.json' -o -name '*.wav' \) -print) ]] ||
		die "An Asahi speaker graph or FIR is installed"
	! grep -Ev '^[[:space:]]*#' "${conf}" | grep -E 'graph[^"/]*\.json|RawSpeakers|asahi-lock-volume' ||
		die "99-asahi.conf still creates a speaker graph, raw speaker rule or volume lock"
	[[ ! -e ${share}/wireplumber/scripts/device/asahi-lock-volume.lua ]] ||
		die "The speaker volume lock is installed"
	local filter
	for filter in $(grep -Ev '^[[:space:]]*#' "${conf}" | grep -o '/usr/share/asahi-audio/[^"]*'); do
		[[ -s ${ED}${filter} ]] || die "99-asahi.conf names ${filter}, which is not installed"
	done
	grep -qF 'session.dont-restore-off-profile = true' "${conf}" || die
	grep -qF 'node.description = "External Headphones"' "${conf}" || die
	grep -qF 'device.routes.default-sink-volume = 0.125' "${conf}" || die
	local script
	for script in device/asahi-headphone-law.lua lib/asahi-headphone-utils.lua \
		default-nodes/aurora-network-sinks.lua default-nodes/aurora-raw-speakers.lua \
		node/aurora-speaker-default.lua; do
		[[ -s ${share}/wireplumber/scripts/${script} ]] || die "${script} is missing"
	done
	[[ -s ${share}/asahi-audio/j704/mic.json && -s ${share}/asahi-audio/j714/headphones.json ]] || die
	"${EPYTHON}" -I "${ED}"/usr/bin/aurora-speaker-stack --help >/dev/null || die
}

pkg_postinst() {
	# Masks the retired speaker daemons and enables speakerguardd v2, unless
	# the owner chose otherwise. Never fails: without a running protection
	# daemon the kernel keeps the speakers at their safe level.
	if [[ -z ${ROOT} ]]; then
		aurora-speaker-stack migrate --on-upgrade || :
	fi
}
