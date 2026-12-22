# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PIN=uboot-aurora
AURORA_REPO=u-boot
AURORA_COMMIT=e03891d1dcb80f94cd7c6f3c7221678547e7c1d2
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora python-any-r1 toolchain-funcs

DESCRIPTION="U-Boot for Apple Silicon Macs (Aurora)"

LICENSE="GPL-2+"
SLOT="0"
KEYWORDS="arm64"
# A boot object for the Mac, not a program for this system.
RESTRICT="strip test"

RDEPEND=">=sys-boot/update-aura-20261023_p17"
DEPEND="
	dev-libs/openssl:=
	net-libs/gnutls:=[pkcs11]
	sys-apps/util-linux
"
BDEPEND="
	${PYTHON_DEPS}
	$(python_gen_any_dep 'dev-python/pyelftools[${PYTHON_USEDEP}] dev-python/setuptools[${PYTHON_USEDEP}]')
	app-alternatives/bc
	app-alternatives/lex
	app-alternatives/yacc
	dev-lang/swig
	sys-apps/dtc
"

QA_PREBUILT="usr/lib/aurora-boot/u-boot-nodtb.bin"

python_check_deps() {
	python_has_version "dev-python/pyelftools[${PYTHON_USEDEP}]" \
		"dev-python/setuptools[${PYTHON_USEDEP}]"
}

src_configure() {
	# update-aura orders U-Boot images by source, never by build time: the
	# version carries the source commit's UTC commit time and the commit
	# (.scmversion), and the build runs at that time. Both come from GitHub's
	# archive of the pinned commit: its pax comment is the commit, every
	# member's mtime the commit time.
	local key
	key=$("${EPYTHON}" -c 'import sys, tarfile
archive = tarfile.open(sys.argv[1])
member = archive.next()
print(member.mtime, archive.pax_headers["comment"])' \
		"${DISTDIR}/${AURORA_REPO}-${AURORA_COMMIT}.tar.gz") || die
	UBOOT_EPOCH=${key%% *}
	[[ ${key#* } == "${AURORA_COMMIT}" ]] || die "The archive is not of ${AURORA_COMMIT}"
	printf -- '-aurora-src.%s-g%.12s\n' "$(date -u -d "@${UBOOT_EPOCH}" +%Y%m%d%H%M%S)" \
		"${AURORA_COMMIT}" > .scmversion || die
	uboot_make apple_m1_defconfig
}

uboot_make() {
	# OpenSSL's headers keep stubs for the removed ENGINE API that the host
	# image tools still call, behind OPENSSL_ENGINE_STUBS.
	SOURCE_DATE_EPOCH=${UBOOT_EPOCH} emake O=build-aurora CROSS_COMPILE= \
		CC="$(tc-getCC)" HOSTCC="$(tc-getBUILD_CC)" PYTHON3="${EPYTHON}" \
		HOSTCFLAGS="${BUILD_CFLAGS:--O2} -DOPENSSL_ENGINE_STUBS" "${@}"
}

src_compile() {
	uboot_make
}

src_install() {
	insinto /usr/lib/aurora-boot
	doins build-aurora/u-boot-nodtb.bin
	# LEGACY-ASAHI(2027-02-28): keep the legacy payload paths while updaters
	# migrate.
	dosym ../aurora-boot/u-boot-nodtb.bin /usr/lib/asahi-boot/u-boot-nodtb.bin
	dosym ../aurora-boot/u-boot-nodtb.bin /usr/lib/asahi-boot-j700/u-boot-nodtb.bin
}

pkg_postinst() {
	# U-Boot changed: compose a new Stage 2 and arm its trial.
	if [[ -z ${ROOT} ]] && type -P update-aura >/dev/null; then
		update-aura || ewarn "update-aura did not update Stage 2; the previous Stage 2 is kept"
	fi
}
