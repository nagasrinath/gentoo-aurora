# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PIN=avd-fw
AURORA_REPO=avd-fw
AURORA_COMMIT=23240ad07345073ae6e12a0323a23418e0664fe2
AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
# The images must match the clang 22 hash manifest alarm-aurora,
# fedora-aurora and debian-aurora share.
LLVM_COMPAT=( 22 )
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora llvm-r2 python-any-r1

DESCRIPTION="Open firmware for the Apple Video Decoder (AVD) of Apple Silicon Macs"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"
# Bare-metal Cortex-M3 images, not programs for this system.
RESTRICT="strip"

BDEPEND="
	${PYTHON_DEPS}
	>=dev-build/meson-1.4.0
	$(llvm_gen_dep '
		llvm-core/clang:${LLVM_SLOT}
		llvm-core/lld:${LLVM_SLOT}
		llvm-core/llvm:${LLVM_SLOT}
	')
"

QA_PREBUILT="usr/lib/firmware/apple/* usr/lib/debug/firmware/apple/*"

pkg_setup() {
	llvm-r2_pkg_setup
	python-any-r1_pkg_setup
}

# The source's cross file, without Portage's flags, which are not for this
# target and would change the images (debian-aurora's rules).
avd_meson() {
	(
		unset CFLAGS CPPFLAGS CXXFLAGS LDFLAGS
		meson "${@}"
	) || die "meson ${1} failed"
}

src_configure() {
	avd_meson setup --cross-file llvm.ini --prefix="${EPREFIX}/usr" "${WORKDIR}/build"
}

src_compile() {
	avd_meson compile -C "${WORKDIR}/build"
	"${EPYTHON}" "${AURORA_PACKAGING}/packages/avd-fw/debian/check-firmware.py" "${WORKDIR}/build" ||
		die "The firmware differs from the shared clang 22 hash manifest"
}

src_test() {
	avd_meson test -C "${WORKDIR}/build" --print-errorlogs
}

src_install() {
	DESTDIR="${D}" avd_meson install -C "${WORKDIR}/build" --no-rebuild
	# Firmware images, not programs.
	fperms 0644 /usr/lib/firmware/apple/avd-fw-{v2-t0,v3-t0,v3-t1,v3-t2,v4-t0,v5-t0,v5-t1,v5-t2}.bin
	# The exact linked symbols, beside the open firmware.
	insinto /usr/lib/debug/firmware/apple
	doins "${WORKDIR}"/build/avd-fw-*.elf
	dodoc docs/queue.md
}
