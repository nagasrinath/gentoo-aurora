# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
inherit aurora systemd

DESCRIPTION="Admit Apple Silicon peripherals after their firmware is extracted"
HOMEPAGE="https://github.com/aurora-silicon/debian-aurora"
S="${AURORA_PACKAGING}/packages/aurora-firmware"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"

# The initrd side is dracut's 98aurora-peripherals, after update-aura's
# 99aurora-firmware extraction (fedora-aurora's and debian-aurora's).
RDEPEND="
	>=sys-boot/update-aura-20261023_p17
	net-wireless/wireless-regdb
	sys-apps/kmod
	sys-apps/util-linux
	sys-kernel/dracut
	app-alternatives/cpio
"

src_install() {
	insinto /usr/lib/modprobe.d
	doins aurora-firmware-order.conf
	exeinto /usr/libexec/aurora
	newexe aurora-peripheral-firmware.sh peripheral-firmware
	exeinto /usr/lib/dracut/modules.d/98aurora-peripherals
	doexe module-setup.sh admit-peripherals.sh
	systemd_dounit aurora-peripherals.service
	aurora_preset 90-aurora-peripherals.preset
}

pkg_postinst() {
	aurora_apply_presets aurora-peripherals.service
}
