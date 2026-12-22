# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# The private bindgen (tools/aurora-bindgen), apfs.ko's Rust engine, and the
# core and alloc it builds from rust-src for the kernel's softfloat target.
CRATES="
	addr2line@0.27.1
	adler2@2.0.1
	aho-corasick@1.1.5
	annotate-snippets@0.11.5
	anstream@0.6.21
	anstyle-parse@0.2.7
	anstyle-query@1.1.5
	anstyle-wincon@3.0.11
	anstyle@1.0.14
	autocfg@1.5.1
	base64@0.22.1
	bitflags@2.13.1
	block-buffer@0.10.4
	block@0.1.6
	cc@1.2.0
	cc@1.4.5
	cexpr@0.6.0
	cfg-if@1.0.4
	cfg-if@1.0.5
	chrono@0.4.45
	clang-sys@1.9.1
	clap@4.4.18
	clap_builder@4.4.18
	clap_complete@4.4.10
	clap_derive@4.4.7
	clap_lex@0.6.0
	colorchoice@1.0.5
	cpufeatures@0.2.17
	crypto-common@0.1.7
	curve25519-dalek-derive@0.1.1
	curve25519-dalek@4.1.3
	digest@0.10.7
	dlmalloc@0.2.14
	ed25519-dalek@2.2.0
	ed25519@2.2.3
	env_logger@0.10.2
	env_logger@0.8.4
	errno@0.3.14
	fastrand@2.5.0
	fiat-crypto@0.2.9
	find-msvc-tools@0.1.12
	foldhash@0.1.5
	foldhash@0.2.0
	fortanix-sgx-abi@0.6.1
	generic-array@0.14.7
	getopts@0.2.24
	getrandom@0.2.17
	getrandom@0.3.4
	gimli@0.34.0
	glob@0.3.4
	hashbrown@0.15.5
	hashbrown@0.17.1
	heck@0.4.1
	hermit-abi@0.5.2
	hermit-abi@0.5.3
	humantime@2.4.0
	is-terminal@0.4.17
	is_terminal_polyfill@1.70.2
	libc@0.2.189
	libloading@0.8.9
	linux-raw-sys@0.12.1
	log@0.4.34
	malloc_buf@0.0.6
	memchr@2.8.3
	minimal-lexical@0.2.1
	miniz_oxide@0.9.1
	moto-rt@0.16.4
	nom@7.1.3
	num-traits@0.2.19
	objc@0.2.7
	object@0.39.1
	once_cell@1.21.4
	once_cell_polyfill@1.70.2
	owo-colors@4.2.3
	prettyplease@0.2.37
	proc-macro2@1.0.107
	quickcheck@1.0.3
	quote@1.0.47
	r-efi-alloc@2.1.0
	r-efi@5.3.0
	rand@0.8.8
	rand@0.9.5
	rand_core@0.6.4
	rand_core@0.9.5
	rand_xorshift@0.4.0
	regex-automata@0.4.18
	regex-syntax@0.8.11
	regex@1.13.1
	rustc-demangle@0.1.28
	rustc-hash@2.1.1
	rustc-literal-escaper@0.0.8
	rustc_version@0.4.1
	rustix@1.1.4
	semver@1.0.28
	sha2@0.10.9
	shlex@1.3.0
	shlex@2.0.1
	signature@2.2.0
	similar@2.7.0
	spin@0.9.9
	strsim@0.10.0
	subtle@2.6.1
	syn@2.0.119
	tempfile@3.27.0
	termcolor@1.4.1
	typenum@1.20.1
	unicode-ident@1.0.24
	unicode-ident@1.0.27
	unicode-width@0.2.2
	unwinding@0.2.10
	utf8parse@0.2.2
	version_check@0.9.5
	vex-sdk@0.27.1
	wasi@0.11.1+wasi-snapshot-preview1
	wasip1@1.0.0
	wasip2@1.0.4+wasi-0.2.12
	wasip3@0.7.0+wasi-0.3.0
	winapi-util@0.1.11
	windows-link@0.2.1
	windows-sys@0.61.2
	wit-bindgen@0.57.1
"

AURORA_PIN=kernel-aurora
AURORA_REPO=linux
AURORA_COMMIT=461837dc60917e21843ca9e27cdceb3bd1bb6315
# kernel-aurora's apfs extra source in sources.json.
APFS_COMMIT=ceffd9e0f3ac4c07498fd773531749d392705839
BINDGEN_PV=0.73.2
AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
AURORA_RUST=1.99.0
AURORA_RUST_COMPONENTS=( rustc cargo rust-std rust-std:aarch64-unknown-none-softfloat rust-src rustfmt )
LLVM_COMPAT=( 23 )
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora cargo llvm-r2 multiprocessing python-any-r1

# <version>-aurora<N>: the name update-aura and 49-aurora-kernel-first.cfg
# boot first.
KV_FULL="${PV%_p*}-aurora${PV##*_p}"

DESCRIPTION="Linux for Apple Silicon Macs (Aurora)"
SRC_URI+="
	$(aurora_github_uri apfs "${APFS_COMMIT}")
	https://codeload.github.com/rust-lang/rust-bindgen/tar.gz/refs/tags/v${BINDGEN_PV}
		-> rust-bindgen-${BINDGEN_PV}.tar.gz
	${CARGO_CRATE_URIS}
"

LICENSE="GPL-2"
# Dependent crate licenses
LICENSE+=" Apache-2.0 BSD MIT Unicode-3.0 ZLIB"
SLOT="${PV}"
KEYWORDS="arm64"
# Modules are signed at build time, which stripping would undo.
RESTRICT="strip test"

# drm/aurora drives M3 and newer GPUs by default; an older Mesa would leave
# the desktop without the GPU. The kernel boots with aura's Stage 2 and the
# speaker protection that holds the amplifiers.
RDEPEND="
	!<media-libs/mesa-27.0.0_pre20261220
	>=media-libs/aurora-audio-4.1_p5
	sys-apps/aurora-userpages
	>=sys-boot/aura-1.0.0_beta12
	sys-boot/update-aura
	sys-firmware/avd-fw
	sys-kernel/dracut
	sys-kernel/installkernel[dracut,grub,-systemd]
"
BDEPEND="
	${PYTHON_DEPS}
	app-alternatives/bc
	app-alternatives/cpio
	app-alternatives/lex
	app-alternatives/yacc
	app-arch/xz-utils
	app-arch/zstd
	dev-lang/perl
	dev-libs/elfutils
	dev-libs/openssl
	dev-util/pahole
	sys-apps/file
	sys-apps/kmod
	virtual/pkgconfig
	$(llvm_gen_dep '
		llvm-core/clang:${LLVM_SLOT}
		llvm-core/lld:${LLVM_SLOT}
		llvm-core/llvm:${LLVM_SLOT}
	')
"

QA_PREBUILT="*"

KBUILD_DIR="${WORKDIR}/build"
KERNEL_DIR="/usr/src/linux-${KV_FULL}"
AURORA_DEBIAN="${AURORA_PACKAGING}/packages/linux-aurora/debian"

pkg_setup() {
	llvm-r2_pkg_setup
	python-any-r1_pkg_setup
}

src_unpack() {
	cargo_src_unpack
	# kernel-aurora's apfs component builds inside the tree, as on the other
	# distributions.
	mv "${WORKDIR}/apfs-${APFS_COMMIT}" "${S}/apfs" || die
}

# The kernel's own build flags only: Portage's CFLAGS and LDFLAGS are for
# programs of this system and would reach the kernel's host tools.
kmake() {
	(
		unset CFLAGS CPPFLAGS CXXFLAGS LDFLAGS
		emake ARCH=arm64 LLVM="$(get_llvm_prefix)/bin/" O="${KBUILD_DIR}" LOCALVERSION= \
			KBUILD_BUILD_HOST=gentoo KBUILD_BUILD_USER=aurora-kernel \
			BINDGEN="${AURORA_DEBIAN}/bindgen-kernel.py" \
			RUSTFMT="${AURORA_RUST_HOME}/bin/rustfmt" "${@}"
	)
}

src_configure() {
	aurora_rust_setup
	export LIBCLANG_PATH="$(get_llvm_prefix)/$(get_libdir)"
	export KBUILD_BUILD_TIMESTAMP="$(date -Ru -d "@$(stat -c %Y "${S}/Makefile")")"

	# The kernel's private bindgen, from the pinned tag and patches its
	# manifest names, built offline against the crates fetched above.
	"${EPYTHON}" tools/aurora-bindgen/build.py --output-dir "${WORKDIR}/private-bindgen" \
		--archive "${DISTDIR}/rust-bindgen-${BINDGEN_PV}.tar.gz" --jobs "$(makeopts_jobs)" ||
		die "Building the private bindgen failed"
	export AURORA_BINDGEN_REAL="${WORKDIR}/private-bindgen/bin/bindgen"

	# The full configuration alarm-aurora and debian-aurora commit, plus the
	# source-pinned asahi.config.
	mkdir -p "${KBUILD_DIR}" || die
	cp "${AURORA_DEBIAN}/config" "${KBUILD_DIR}/.config" || die
	scripts/kconfig/merge_config.sh -m -O "${KBUILD_DIR}" "${KBUILD_DIR}/.config" arch/arm64/configs/asahi.config || die
	scripts/config --file "${KBUILD_DIR}/.config" --set-str LOCALVERSION "-${KV_FULL#*-}" \
		--disable LOCALVERSION_AUTO || die
	kmake olddefconfig
	"${EPYTHON}" "${AURORA_DEBIAN}/validate-config.py" arch/arm64/configs/asahi.config "${KBUILD_DIR}/.config" ||
		die "Kconfig dropped requested capabilities"
	# The monitor-free aura moves the kernel into the CTXR window.
	grep -qx 'CONFIG_ARM64_CTXR_EXECMEM=y' "${KBUILD_DIR}/.config" || die "CONFIG_ARM64_CTXR_EXECMEM is not set"
	grep -qx 'CONFIG_RUST=y' "${KBUILD_DIR}/.config" || die "CONFIG_RUST is not set"
	# Desktop images need LUKS root unlock, Bluetooth, a firewall, removable
	# exFAT media and generic HID input.
	local option
	for option in DM_CRYPT DM_INTEGRITY BT NF_TABLES EXFAT_FS HID_GENERIC; do
		grep -Eqx "CONFIG_${option}=[ym]" "${KBUILD_DIR}/.config" || die "aurora-kernel requires CONFIG_${option}"
	done
	kmake prepare
	local release
	release=$(kmake -s kernelrelease) || die
	[[ ${release} == "${KV_FULL}" ]] || die "Kernel release ${release}, expected ${KV_FULL}"
}

src_compile() {
	kmake Image modules dtbs
	# apfs.ko: kmod/Makefile builds the Rust engine with cargo, then links it
	# with the C glue against this tree.
	(
		unset CFLAGS CPPFLAGS CXXFLAGS LDFLAGS
		emake -C apfs/kmod LLVM="$(get_llvm_prefix)/bin/" KDIR="${KBUILD_DIR}" LOCALVERSION= \
			BINDGEN="${AURORA_DEBIAN}/bindgen-kernel.py" modules
	)
}

src_install() {
	local modules=/usr/lib/modules/${KV_FULL}
	kmake INSTALL_MOD_PATH="${ED}/usr" INSTALL_MOD_STRIP=1 modules_install
	# Installed with the kernel's modules, so modules_install signs it with
	# this build's key, as the lockdown requires, and depmod indexes it.
	kmake M="${S}/apfs/kmod" INSTALL_MOD_PATH="${ED}/usr" INSTALL_MOD_DIR=extra \
		INSTALL_MOD_STRIP=1 modules_install
	depmod -ae -F "${KBUILD_DIR}/System.map" -b "${ED}/usr" "${KV_FULL}" || die
	tail -c 28 "${ED}${modules}/extra/apfs.ko" | grep -q '~Module signature appended~' ||
		die "apfs.ko is not signed"
	grep -qE '(^|/)extra/apfs\.ko:' "${ED}${modules}/modules.dep" || die "apfs.ko is not in modules.dep"

	# The Apple device trees with their DT ABI generation, which update-aura
	# composes into Stage 2.
	insinto "${modules}/dtb/apple"
	doins "${KBUILD_DIR}"/arch/arm64/boot/dts/apple/*.dtb
	insinto "${modules}"
	doins "${AURORA_DEBIAN}/dtb-abi"

	# What out-of-tree module builds need (alarm-aurora's linux-aurora-headers),
	# and the image installkernel installs. GRUB boots the uncompressed EFI
	# stub Image, as on the other distributions.
	rm -f "${ED}${modules}"/{build,source} || die
	# install-headers asks this make command for the kernel release.
	local kmake_command="make ARCH=arm64 LLVM=$(get_llvm_prefix)/bin/ O=${KBUILD_DIR} LOCALVERSION="
	"${AURORA_DEBIAN}/install-headers" "${KBUILD_DIR}" "${ED}${KERNEL_DIR}" "${kmake_command}" ||
		die "Installing the headers failed"
	insinto "${KERNEL_DIR}/arch/arm64/boot"
	doins "${KBUILD_DIR}/arch/arm64/boot/Image"
	insinto "${KERNEL_DIR}/include/config"
	doins "${KBUILD_DIR}/include/config/kernel.release"
	dosym "../../../src/linux-${KV_FULL}" "${modules}/build"
	dosym "../../../src/linux-${KV_FULL}" "${modules}/source"
}

pkg_postinst() {
	if [[ -n ${ROOT} ]]; then
		ewarn "Run installkernel ${KV_FULL} inside ${ROOT} to install this kernel there."
		return
	fi
	# dracut makes /boot/initramfs-${KV_FULL}.img, GRUB adds the entry and
	# keeps its lookups on the startup disk, and update-aura refreshes
	# Stage 2 (installkernel's plugins).
	installkernel "${KV_FULL}" "${EROOT}${KERNEL_DIR}/arch/arm64/boot/Image" \
		"${EROOT}${KERNEL_DIR}/System.map" || die "installkernel ${KV_FULL} failed"
	ln -sfn "linux-${KV_FULL}" "${EROOT}/usr/src/linux" || die
}

pkg_postrm() {
	[[ -z ${REPLACED_BY_VERSION} && -z ${ROOT} ]] || return
	# installkernel's copies are not this package's files.
	local file
	for file in vmlinuz System.map config initramfs; do
		rm -f "${EROOT}/boot/${file}-${KV_FULL}"{,.old} "${EROOT}/boot/${file}-${KV_FULL}.img"{,.old}
	done
	if type -P update-grub >/dev/null && [[ -f ${EROOT}/boot/grub/grub.cfg ]]; then
		update-grub || ewarn "update-grub failed; the boot menu still names ${KV_FULL}"
	fi
	# Removing a kernel that needs an older DT ABI lets the newest kernel's
	# trees through (debian-aurora's postrm.d hook).
	if type -P update-aura >/dev/null; then
		update-aura || ewarn "update-aura did not update Stage 2; the previous Stage 2 is kept"
	fi
}
