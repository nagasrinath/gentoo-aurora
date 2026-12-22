# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PIN=kernel-aurora
AURORA_REPO=linux
AURORA_COMMIT=461837dc60917e21843ca9e27cdceb3bd1bb6315
AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
inherit aurora toolchain-funcs

DESCRIPTION="Run programs with 4K userspace pages on the Aurora kernel"

LICENSE="GPL-2"
SLOT="0"
KEYWORDS="arm64"

src_unpack() {
	# The launcher includes the kernel tree's prctl.h, so its numbers match
	# the kernel's; nothing else of the tree is needed.
	tar -xzf "${DISTDIR}/${AURORA_REPO}-${AURORA_COMMIT}.tar.gz" -C "${WORKDIR}" \
		"${AURORA_REPO}-${AURORA_COMMIT}"/tools/aurora-userpages \
		"${AURORA_REPO}-${AURORA_COMMIT}"/include/uapi/linux/prctl.h || die
	unpack "debian-aurora-${AURORA_PACKAGING_COMMIT}.tar.gz"
}

src_compile() {
	emake -C tools/aurora-userpages CC="$(tc-getCC)"
}

src_install() {
	dobin tools/aurora-userpages/userpages
	dodoc tools/aurora-userpages/README.rst
	# user4k=on on GRUB's command line, unless /etc/default/grub sets user4k=.
	insinto /etc/default/grub.d
	doins "${AURORA_PACKAGING}"/packages/linux-aurora/debian/50-aurora-user4k.cfg
}

pkg_postinst() {
	if [[ -z ${ROOT} && -f /boot/grub/grub.cfg ]] && type -P update-grub >/dev/null; then
		update-grub || ewarn "update-grub failed; user4k=on reaches the next boot only after update-grub"
	fi
}
