# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

CRATES="
	bitflags@2.13.0
	block-buffer@0.10.4
	cfg-if@1.0.5
	cpufeatures@0.2.17
	crypto-common@0.1.7
	digest@0.10.7
	ed25519-compact@2.6.1
	generic-array@0.14.7
	libc@0.2.191
	log@0.4.33
	sha1_smol@1.0.1
	sha2@0.10.9
	typenum@1.20.1
	uuid@1.23.4
	version_check@0.9.5
"

declare -A GIT_CRATES=(
	[fatfs]='https://github.com/aurora-silicon/fatfs;7d505fbfa37a945af5549517f47c1d2e87a8333e;fatfs-%commit%'
)

AURORA_PIN=aura
AURORA_REPO=aura
AURORA_COMMIT=0941b16483614897eaa40525ea19d15421e9be48
AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
AURORA_RUST=1.99.0
AURORA_RUST_COMPONENTS=( rustc cargo rust-std rust-std:aarch64-unknown-none-softfloat )
LLVM_COMPAT=( 23 )
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora cargo llvm-r2 python-any-r1

# Stage 1 stays at the published v1.0.0b23 release (aura's extra sources in
# sources.json): its binaries verbatim, so their digests match the signed
# release manifest and the SEP attestation, and its tree for the
# secure-flavour Stage 1 and the enrolment tools.
STAGE1_TAG=1.0.0b23
# The Stage 2 label: sources.json's aura version.
AURA_VERSION_TAG=1.0.0b23.1
STAGE1_COMMIT=11f47bfdc777da4dbbc44524ffe83883099c4c5e
STAGE1_RAW_SHA256=c127a22605d6e6d1173fbab5f17e7006d8ec7c826216a6377c8ec5753204b5fe
STAGE1_MACHO_SHA256=ee6b7a511ab14384f2b03c2991da1f6f3c57c4d46b5c857f2237e2e49d679cf3
STAGE1_BOOT_MACHO_SHA256=ba4e99ca191dae351fb81d3ac30743b3e04edc9e4bc032575d2ed1de9a03b7d2

DESCRIPTION="Aurora Silicon boot loader for Apple Silicon Macs"
SRC_URI+="
	$(aurora_github_uri aura "${STAGE1_COMMIT}")
	https://github.com/aurora-silicon/aura/releases/download/v${STAGE1_TAG}/aura-${STAGE1_TAG}-stage1.zip
	${CARGO_CRATE_URIS}
"

LICENSE="MIT GPL-2 BSD-2 BSD CC0-1.0 OFL-1.1"
# Dependent crate licenses
LICENSE+=" Apache-2.0 MIT Unicode-3.0 ZLIB"
SLOT="0"
KEYWORDS="arm64"
# Boot objects for the Mac, not programs for this system.
RESTRICT="strip test"

RDEPEND="
	>=sys-boot/update-aura-20261023_p17
	>=sys-boot/uboot-aurora-2026.07_p16
"
BDEPEND="
	${PYTHON_DEPS}
	app-arch/unzip
	$(llvm_gen_dep '
		llvm-core/clang:${LLVM_SLOT}
		llvm-core/lld:${LLVM_SLOT}
		llvm-core/llvm:${LLVM_SLOT}
	')
"

QA_PREBUILT="usr/lib/aurora-boot/* usr/share/aura/stage1/*"

STAGE1_S="${WORKDIR}/aura-${STAGE1_COMMIT}"
STAGE1_RELEASE="${WORKDIR}/stage1-release"
AURA_DEBIAN="${AURORA_PACKAGING}/packages/aura/debian"

pkg_setup() {
	llvm-r2_pkg_setup
	python-any-r1_pkg_setup
}

src_unpack() {
	cargo_src_unpack
	mkdir "${STAGE1_RELEASE}" || die
	cd "${STAGE1_RELEASE}" || die
	unpack "aura-${STAGE1_TAG}-stage1.zip"
}

src_configure() {
	aurora_rust_setup
	# A monitor-free aura moves the kernel into the CTXR window, so it needs
	# a kernel built with CONFIG_ARM64_CTXR_EXECMEM.
	if [[ -f src/ctxr_exec.c || ! -f src/monitor.c ]]; then
		AURA_MONITOR_FREE=1
	fi
	# A package build never asserts hardware qualification.
	"${EPYTHON}" "${AURA_DEBIAN}"/validate-qualification.py --build-only \
		"${AURA_DEBIAN}"/build-qualification.json "${AURORA_COMMIT}" || die
}

aura_make() {
	emake RELEASE=1 CHAINLOADING=1 USE_CLANG=1 BUILTIN_LOGO=aurora EXTRA_CFLAGS=-Oz "${@}"
}

src_compile() {
	local stage1=${WORKDIR}/stage1
	mkdir "${stage1}" || die
	cp "${STAGE1_RELEASE}"/aura.bin "${stage1}"/aura-raw.bin || die
	cp "${STAGE1_RELEASE}"/{aura.macho,aura-boot.macho} "${stage1}"/ || die
	sha256sum -c - <<-EOT || die "A Stage 1 binary differs from the published release"
		${STAGE1_RAW_SHA256}  ${stage1}/aura-raw.bin
		${STAGE1_MACHO_SHA256}  ${stage1}/aura.macho
		${STAGE1_BOOT_MACHO_SHA256}  ${stage1}/aura-boot.macho
	EOT

	# The secure-flavour Stage 1, from source, carrying a key whose private
	# half is never written down until aurora-secboot fills its key block.
	pushd "${STAGE1_S}" >/dev/null || die
	"${EPYTHON}" "${AURA_DEBIAN}"/nobody-key.py > "${stage1}"/nobody.pub || die
	AURA_VERSION_TAG=${STAGE1_TAG} aura_make SECBOOT=audit SECBOOT_FLAVOUR=secure \
		SECBOOT_PUBKEY="${stage1}"/nobody.pub
	cp build/aura.bin "${stage1}"/aura-secure-raw.bin || die
	cp build/aura-boot.macho "${stage1}"/aura-secure-boot.macho || die
	popd >/dev/null || die

	# ESP Stage 2. The archive lacks git distances and VERSION stays at the
	# base beta; the packaged point release labels Stage 2 for upgrade order.
	AURA_VERSION_TAG=${AURA_VERSION_TAG} aura_make ESP_STAGE2=1
}

src_install() {
	insinto /usr/lib/aurora-boot
	doins build/aura.bin
	# LEGACY-ASAHI(2027-02-28): keep the legacy payload paths while updaters
	# migrate.
	dosym ../aurora-boot/aura.bin /usr/lib/asahi-boot/m1n1.bin
	dosym ../aurora-boot/aura.bin /usr/lib/m1n1-neo/m1n1.bin
	insinto /usr/share/aura
	# Without the monitor, update-aura stops writing boot.bin on Mach-O Macs.
	[[ -n ${AURA_MONITOR_FREE} ]] && newins - monitor-free < /dev/null
	insinto /usr/share/aura/stage1
	doins "${WORKDIR}"/stage1/{aura-raw.bin,aura-boot.macho,aura.macho,aura-secure-raw.bin,aura-secure-boot.macho}
	insinto /usr/share/aura/tools
	doins "${STAGE1_S}"/tools/{fill_stage1_config.py,secboot_sign.py,macho_boot_object.py}
	newins "${STAGE1_S}"/tools/recovery/enroll-stage1.sh enroll-stage1.sh
	dodoc "${AURA_DEBIAN}"/build-qualification.json
}

pkg_postinst() {
	# aura changed: compose a new Stage 2 and arm its trial (debian-aurora's
	# dpkg trigger). An image build has no device tree; it writes Stage 2
	# itself.
	if [[ -z ${ROOT} ]] && type -P update-aura >/dev/null; then
		update-aura || ewarn "update-aura did not update Stage 2; the previous Stage 2 is kept"
	fi
}
