# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
inherit aurora

DESCRIPTION="Aurora boot integration for Apple Silicon Macs (Gentoo)"
HOMEPAGE="https://github.com/aurora-silicon/gentoo-aurora"
S="${AURORA_PACKAGING}/packages/aurora-boot"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"

# The initrd is dracut's, with debian-aurora's Aurora modules (the contents
# and order of alarm-aurora's mkinitcpio hooks). installkernel installs each
# kernel as /boot/vmlinuz-<release> with /boot/initramfs-<release>.img and
# regenerates grub.cfg.
RDEPEND="
	app-arch/zstd
	sys-apps/util-linux
	sys-boot/grub[grub_platforms_efi-64]
	sys-kernel/dracut
	sys-kernel/installkernel[dracut,grub,-systemd]
"

src_install() {
	insinto /usr/lib/dracut/dracut.conf.d
	doins dracut/90-aurora.conf
	local module
	for module in 91aurora-usb4 91aurora-display 91aurora-early-kms; do
		exeinto /usr/lib/dracut/modules.d/${module}
		doexe dracut/${module}/*
	done

	# Gentoo's grub-mkconfig reads only /etc/default/grub. The image build
	# appends grub-d.cfg to it, so the drop-ins below apply as on Debian.
	insinto /etc/default/grub.d
	doins "${FILESDIR}"/40-aurora-console.cfg grub/45-aurora-mte.cfg
	insinto /usr/share/aurora-boot
	doins "${FILESDIR}"/grub-d.cfg
	dosbin "${FILESDIR}"/update-grub
	exeinto /usr/lib/kernel/postinst.d
	doexe "${FILESDIR}"/95-aurora-grub.install

	# The Touch ID sensor is the power button: a short press suspends, a long
	# one powers off. The other distributions get this logind drop-in with
	# aurora-sep, which Gentoo does not carry yet; it is installed under the
	# same name, so aurora-sep can take it over unchanged.
	insinto /usr/lib/systemd/logind.conf.d
	newins "${AURORA_PACKAGING}"/packages/aurora-sep/logind-aurora-sep.conf 05-aurora-sep.conf
	# In Plasma, PowerDevil handles the button instead of logind; aurora-sep's
	# powerdevilrc makes its short press suspend there too, not open the
	# logout screen.
	insinto /etc/xdg
	doins "${AURORA_PACKAGING}"/packages/aurora-sep/powerdevilrc

	# Gentoo's systemd ships Arch's disable-everything 99-default.preset, so
	# debian-aurora's 99-aurora-default.preset is not needed.
	aurora_preset "${FILESDIR}"/80-aurora-image.preset \
		"${FILESDIR}"/81-aurora-image-enable.preset preset/85-aurora-enable.preset
	aurora_user_preset preset/user/85-aurora-enable.preset
}

pkg_postinst() {
	if [[ -f ${EROOT}/etc/default/grub ]] &&
		! grep -q '/etc/default/grub.d/\*\.cfg' "${EROOT}/etc/default/grub"; then
		ewarn "${EROOT}/etc/default/grub does not read /etc/default/grub.d, where"
		ewarn "Aurora keeps its GRUB settings. Append the lines in"
		ewarn "${EROOT}/usr/share/aurora-boot/grub-d.cfg to it and run update-grub."
	fi
}
