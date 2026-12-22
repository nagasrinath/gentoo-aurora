# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
inherit aurora systemd tmpfiles udev

DESCRIPTION="Aurora system drop-ins awaiting named upstream fixes"
HOMEPAGE="https://github.com/aurora-silicon/debian-aurora"
S="${AURORA_PACKAGING}/packages/aurora-system-fixes"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"

RDEPEND="
	>=net-wireless/bluez-5.87
	net-wireless/iw
	sys-apps/ethtool
	sys-apps/systemd
	sys-process/procps
	virtual/udev
"

src_test() {
	bash -n aurora-wake-for-network || die
	grep -qx 'hwdec=auto-safe' mpv.conf || die
	grep -qx 'ExecStart=/usr/libexec/nm-dispatcher --persist' nm-dispatcher-persist.conf || die
	grep -Fqx 'g accel -' aurora-accel.sysusers || die
}

src_install() {
	local unit
	# Paths as in alarm-aurora and debian-aurora (merged /usr); Gentoo's
	# NetworkManager also runs /usr/libexec/nm-dispatcher.
	insinto /usr/lib/systemd/system/var-swap-swapfile2.swap.d
	doins 50-after-swapfile.conf
	udev_dorules 61-aurora-dmi-id.rules 62-aurora-gpu-render-only.rules \
		63-aurora-wake-for-network.rules 63-aurora-wake-usb-hid.rules \
		64-aurora-trackpad-clicks.rules 66-aurora-ddc-i2c.rules 70-aurora-accel.rules
	exeinto /usr/lib/aurora
	doexe aurora-wake-for-network
	insinto /usr/lib/sysusers.d
	newins aurora-accel.sysusers aurora-accel.conf
	insinto /usr/share/glib-2.0/schemas
	doins 60_aurora-apple-keys.gschema.override
	insinto /usr/lib/udev/hwdb.d
	doins 60-aurora-dmi-vendor.hwdb 60-aurora-gpu-switcheroo.hwdb
	insinto /usr/lib/systemd/system.conf.d
	doins 90-aurora-reboot-watchdog.conf 90-aurora-mount-ratelimit.conf \
		90-aurora-shutdown-timeouts.conf
	insinto /usr/lib/systemd/user.conf.d
	newins 90-aurora-user-shutdown-timeouts.conf 90-aurora-shutdown-timeouts.conf
	# Wanted by sysinit.target from the package itself (a static link, as in
	# alarm-aurora), so upgrades get it too; ConditionFirmware skips machines
	# that are not Apple silicon Macs.
	systemd_dounit aurora-power-defaults.service
	dosym ../aurora-power-defaults.service /usr/lib/systemd/system/sysinit.target.wants/aurora-power-defaults.service
	for unit in drkonqi-coredump-cleanup.timer drkonqi-sentry-postman.path; do
		insinto /usr/lib/systemd/user/${unit}.d
		newins drkonqi-ordering.conf 50-aurora-ordering.conf
	done
	insinto /etc/mpv
	doins mpv.conf
	insinto /usr/lib/systemd/system/NetworkManager-dispatcher.service.d
	newins nm-dispatcher-persist.conf 50-aurora-persist.conf
	dotmpfiles 99-aurora-mthp-2m.conf
	insinto /usr/lib/systemd/system/systemd-binfmt.service.d
	newins binfmt-eager-mount.conf 50-aurora-eager-mount.conf
	insinto /usr/lib/systemd/system/rsyslog.service.d
	newins rsyslog-ordering.conf 50-aurora-ordering.conf
	insinto /usr/lib/systemd/system/fwupd-refresh.service.d
	newins fwupd-refresh-time-sync.conf 50-aurora-time-sync.conf
}

pkg_postinst() {
	udev_reload
	tmpfiles_process 99-aurora-mthp-2m.conf
	# The accel group of 70-aurora-accel.rules.
	systemd-sysusers --root="${EROOT:-/}" aurora-accel.conf || ewarn "Could not create the accel group"
	if [[ -z ${ROOT} && -S /run/udev/control ]] && ! systemd-detect-virt -q --chroot; then
		# A change event does not reapply GROUP and MODE to an existing node.
		udevadm trigger --action=add --subsystem-match=accel >/dev/null 2>&1
		/usr/lib/aurora/aurora-wake-for-network >/dev/null 2>&1
	fi
}

pkg_postrm() {
	udev_reload
}
