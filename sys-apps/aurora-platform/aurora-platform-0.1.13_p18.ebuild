# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PIN=aurora-firstboot
AURORA_REPO=aurora-platform
AURORA_COMMIT=3ef4cd0df1703c17966f24f92a19431f85c492e9
AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora python-single-r1 udev

DESCRIPTION="Aurora per-install root encryption, Linux owner setup and platform services"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"
IUSE="+cec gamemode secboot"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"

# The converter needs cryptsetup 2.8 or newer; the initrd unlock needs
# systemd-cryptsetup, keyctl, util-linux's lsblk and a full awk.
RDEPEND="
	${PYTHON_DEPS}
	app-admin/sudo
	app-alternatives/awk
	app-shells/bash
	>=sys-fs/cryptsetup-2.8
	sys-apps/coreutils
	sys-apps/kbd
	sys-apps/keyutils
	sys-apps/shadow
	sys-apps/systemd[cryptsetup]
	sys-apps/util-linux
	sys-fs/btrfs-progs
	sys-fs/e2fsprogs
	sys-kernel/dracut
	sys-power/power-profiles-daemon
	sys-process/procps
	cec? ( media-libs/libv4l[utils] )
	gamemode? ( games-util/gamemode )
	secboot? (
		app-crypt/sbsigntools
		dev-libs/openssl
		sys-apps/systemd[boot,ukify]
	)
"

src_compile() {
	# The Makefile's default goal installs.
	:
}

src_test() {
	"${EPYTHON}" -m unittest discover -s tests || die
}

src_install() {
	local targets=( install-common install-dracut install-power )
	use cec && targets+=( install-cec )
	use gamemode && targets+=( install-gamemode )
	use secboot && targets+=( install-secboot )
	emake DESTDIR="${D}" PREFIX="${EPREFIX}/usr" SYSCONFDIR="${EPREFIX}/etc" \
		LOCALSTATEDIR="${EPREFIX}/var" "${targets[@]}"

	local debian="${AURORA_PACKAGING}/packages/aurora-platform/debian"
	# From aurora-platform#163, which the pin predates (as debian-aurora).
	insinto /usr/lib/systemd/system/plasmalogin.service.d
	newins "${debian}"/aurora-plasmalogin-notch.conf aurora-notch.conf
	aurora_preset "${debian}"/90-aurora-firstboot.preset "${debian}"/90-aurora-power-budget.preset
	if use cec; then
		aurora_preset "${AURORA_PACKAGING}"/packages/aurora-cec/debian/90-aurora-cec.preset
	fi
	if use secboot; then
		aurora_preset "${debian}"/90-aurora-secboot.preset
		# installkernel's traditional layout runs /usr/lib/kernel/postinst.d,
		# not systemd's kernel-install plugins.
		rm "${ED}"/usr/lib/kernel/install.d/92-aurora-secboot.install || die
		exeinto /usr/lib/kernel/postinst.d
		doexe "${FILESDIR}"/97-aurora-secboot.install
		keepdir /var/lib/aurora/secboot
		fperms 0700 /var/lib/aurora/secboot
	fi
	python_fix_shebang "${ED}"/usr/lib/aurora "${ED}"/usr/libexec/aurora
	use secboot && python_fix_shebang "${ED}"/usr/bin/aurora-secboot
}

pkg_postinst() {
	use cec && udev_reload
	aurora_apply_presets aurora-firstboot.service aurora-initrd-keymap.path \
		aurora-power-budget.service aurora-power-modes.service
	use cec && aurora_apply_presets aurora-cec-sleep.service
	use secboot && aurora_apply_presets aurora-secboot-adopt.service
}

pkg_postrm() {
	use cec && udev_reload
}
