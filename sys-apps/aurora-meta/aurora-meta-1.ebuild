# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="Aurora's hardware stack for Apple Silicon Macs (Gentoo)"
HOMEPAGE="https://github.com/aurora-silicon/gentoo-aurora"
S="${WORKDIR}"

LICENSE="metapackage"
SLOT="0"
KEYWORDS="arm64"
IUSE="gnome kde"
REQUIRED_USE="?? ( gnome kde )"

# alarm-aurora's and debian-aurora's image package lists, with Gentoo's
# names; docs/alarm-parity.md lists what is not carried yet.
RDEPEND="
	app-admin/sudo
	app-arch/lzfse
	media-libs/alsa-ucm-conf-aurora
	media-libs/aurora-audio
	media-libs/libva-v4l2-request
	media-libs/mesa[video_cards_asahi,vulkan]
	media-sound/aurora-speaker-upgrade
	media-sound/speakerguardd-v2
	media-video/pipewire[sound-server]
	net-misc/networkmanager
	net-wireless/bluez
	net-wireless/wireless-regdb
	sec-keys/openpgp-keys-aurora
	sys-apps/aurora-platform[cec]
	sys-apps/aurora-system-fixes
	sys-apps/aurora-userpages
	sys-apps/bolt
	sys-boot/aura
	sys-boot/aurora-boot
	sys-boot/uboot-aurora
	sys-boot/update-aura
	sys-firmware/aurora-firmware
	sys-firmware/avd-fw
	sys-fs/btrfs-progs
	sys-fs/cryptsetup
	sys-fs/dosfstools
	sys-kernel/aurora-kernel
	x11-themes/aurora-logos
	gnome? (
		gnome-base/gdm
		gnome-base/gnome-initial-setup
		gnome-extra/zenity
		sys-apps/iio-sensor-proxy
		sys-boot/plymouth
		sys-boot/plymouth-theme-aurora
	)
	kde? (
		kde-apps/kdialog
		kde-plasma/plasma-login-manager
		kde-plasma/plasma-setup
		sys-apps/iio-sensor-proxy
		sys-boot/plymouth
		sys-boot/plymouth-theme-aurora
	)
"
