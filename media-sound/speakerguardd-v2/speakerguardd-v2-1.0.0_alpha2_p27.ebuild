# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

CRATES="
	adler2@2.0.1
	autocfg@1.5.1
	bitflags@2.13.2
	block-buffer@0.10.4
	cfg-if@1.0.5
	chacha20@0.10.2
	core_detect@1.0.0
	cpufeatures@0.2.17
	cpufeatures@0.3.1
	crc32fast@1.5.4
	crypto-common@0.1.7
	digest@0.10.7
	filetime@0.2.29
	flate2@1.1.10
	generic-array@0.14.7
	getrandom@0.4.3
	itoa@1.0.18
	libc@0.2.191
	libm@0.2.16
	memchr@2.8.3
	miniz_oxide@0.9.1
	num-traits@0.2.19
	proc-macro2@1.0.107
	proptest@1.12.0
	quote@1.0.47
	r-efi@6.0.0
	rand@0.10.3
	rand_core@0.10.1
	rand_xorshift@0.5.0
	regex-syntax@0.8.11
	serde@1.0.229
	serde_core@1.0.229
	serde_derive@1.0.229
	serde_json@1.0.154
	sha2@0.10.9
	simd-adler32@0.3.10
	syn@3.0.9
	tar@0.4.46
	typenum@1.20.1
	unarray@0.1.4
	unicode-ident@1.0.27
	version_check@0.9.5
	zmij@1.0.23
"

AURORA_PIN=speakerguardd-v2
AURORA_REPO=speakerguardd
AURORA_COMMIT=8fda6b077471fb1fe02e2220e36f876709d23da2
AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
PYTHON_COMPAT=( python3_{11..14} )
RUST_MIN_VER="1.85.0"
inherit aurora cargo python-single-r1 systemd

DESCRIPTION="Speaker protection for Apple Silicon Macs that works the way macOS's does"
SRC_URI+=" ${CARGO_CRATE_URIS}"

LICENSE="MIT"
# Dependent crate licenses
LICENSE+=" Apache-2.0 MIT Unicode-3.0"
SLOT="0"
KEYWORDS="arm64"
IUSE="test"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"
RESTRICT="!test? ( test )"

# The speaker graph runs in Aurora's PipeWire only (aurora-speaker-graph:
# debian-aurora's pipewire-speaker-graph (= 3)), with its LV2 filter-graph
# plugin.
RDEPEND="
	${PYTHON_DEPS}
	>=media-libs/aurora-audio-4.1_p1
	media-sound/alsa-utils
	>=media-video/pipewire-1.6.12-r100[aurora-speaker-graph(-),lv2]
	sys-apps/systemd
"
BDEPEND="${PYTHON_DEPS}"

# The programs go to /usr/libexec/speakerguardd-v2 (upstream's and
# fedora-aurora's directory, which aurora-speaker-upgrade looks in first).
LX=/usr/libexec/speakerguardd-v2
# The crates this package ships; the rig and benchmark crates stay out.
SGV2_CRATES=( -p sgv2-core -p sgv2-lv2 -p sgv2-supervisor -p aurora-speaker-tuning )

QA_FLAGS_IGNORED="usr/lib.*/lv2/sgv2.lv2/libsgv2_lv2.so"

pkg_setup() {
	rust_pkg_setup
	python-single-r1_pkg_setup
}

src_configure() {
	# The upstream units under their speakerguardd-v2 names, programs moved
	# to ${LX}; units.py fails if a line the stack depends on is missing.
	"${EPYTHON}" "${AURORA_PACKAGING}"/packages/speakerguardd-v2/debian/units.py \
		"${LX}" "${WORKDIR}"/units || die "The speakerguardd units do not have the stack's lines"
	cargo_src_configure
}

src_compile() {
	cargo_src_compile "${SGV2_CRATES[@]}"
}

src_test() {
	cargo_src_test "${SGV2_CRATES[@]}"
	local test
	for test in provision wiring session verify; do
		"${EPYTHON}" -I packaging/session/test_${test}.py || die "test_${test}.py failed"
	done
}

src_install() {
	local out=$(cargo_target_dir)
	exeinto "${LX}"
	doexe "${out}"/speakerguardd
	doexe packaging/session/speakerguardd-{provision,gate,selfcheck,session}
	insinto "${LX}"
	doins packaging/session/{wiring,gen}.py
	dobin "${out}"/aurora-speaker-tuning

	local lv2=/usr/$(get_libdir)/lv2/sgv2.lv2
	insinto "${lv2}"
	doins crates/sgv2-lv2/lv2/sgv2.lv2/*.ttl
	exeinto "${lv2}"
	doexe "${out}"/libsgv2_lv2.so
	# Every plugin the bundle names must be the library installed beside it.
	! grep -ho 'lv2:binary <[^>]*>' "${ED}${lv2}"/*.ttl | grep -v '<libsgv2_lv2.so>' ||
		die "sgv2.lv2 names a library it does not carry"

	# The fleet gate's data and the macOS parity attestation, unchanged from
	# upstream; every per-board value is derived from the Mac's device tree
	# and tuning at run time (wiring.py). The per-machine graphs are reference
	# data: provisioning generates the machine's own.
	insinto /usr/share/speakerguardd
	doins packaging/session/{gate,parity}.json
	insinto /usr/share/speakerguardd/pipewire
	doins packaging/pipewire/sgv2-*.conf
	insinto /usr/share/speakerguardd/wireplumber
	doins packaging/wireplumber/60-sgv2-*.conf

	local unit
	for unit in speakerguardd-v2{,-provision,-mic,-selfcheck,-switchtest,-seat,-sleep}.service \
		speakerguardd-v2-seat.path; do
		systemd_dounit "${WORKDIR}/units/${unit}"
	done
	systemd_douserunit "${WORKDIR}"/units/speakerguardd-v2-{session,graph}.service
	local debian="${AURORA_PACKAGING}"/packages/speakerguardd-v2/debian
	aurora_preset "${debian}"/90-speakerguardd-v2.preset
	(
		insinto /usr/lib/systemd/user-preset
		newins "${debian}"/90-speakerguardd-v2.user-preset 90-speakerguardd-v2.preset
	)

	python_fix_shebang "${ED}${LX}"
	dodoc README.md docs/DESIGN.md docs/NEW-PLATFORM.md packaging/etc/speakerguardd.conf.example
}

pkg_postinst() {
	# Enabled as alarm-aurora's package enables them; the gate in every unit
	# decides whether anything runs. No unit is started or restarted here: a
	# change takes effect at the next boot.
	aurora_apply_presets speakerguardd-v2.service speakerguardd-v2-mic.service \
		speakerguardd-v2-seat.path speakerguardd-v2-sleep.service
	aurora_apply_user_presets speakerguardd-v2-graph.service speakerguardd-v2-session.service
}
