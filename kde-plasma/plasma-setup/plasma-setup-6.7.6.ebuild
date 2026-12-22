# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

KFMIN=6.26.0
QTMIN=6.11.2
inherit ecm plasma.kde.org

DESCRIPTION="First-run setup wizard for KDE Plasma that creates the initial user account"
HOMEPAGE="https://invent.kde.org/plasma/plasma-setup"

LICENSE="BSD-2 CC0-1.0 GPL-2+ GPL-3+ LGPL-2+ LGPL-2.1+ || ( LGPL-2.1 LGPL-3 )"
SLOT="0"
KEYWORDS="arm64"

DEPEND="
	>=dev-qt/qtbase-${QTMIN}:6[dbus,gui]
	>=dev-qt/qtdeclarative-${QTMIN}:6
	>=dev-qt/qtsvg-${QTMIN}:6
	>=kde-frameworks/kauth-${KFMIN}:6
	>=kde-frameworks/kconfig-${KFMIN}:6
	>=kde-frameworks/kcoreaddons-${KFMIN}:6
	>=kde-frameworks/ki18n-${KFMIN}:6
	>=kde-frameworks/kirigami-${KFMIN}:6
	>=kde-frameworks/kitemmodels-${KFMIN}:6
	>=kde-frameworks/kpackage-${KFMIN}:6
	>=kde-frameworks/kwindowsystem-${KFMIN}:6
	>=kde-plasma/libkscreen-${KDE_CATV}:6
	>=kde-plasma/plasma-workspace-${KDE_CATV}:6
"
# kcm_keyboard and kicker (plasma-desktop), the network module (plasma-nm),
# the time zone map (qtlocation), and useradd/usermod/chpasswd (shadow).
RDEPEND="
	${DEPEND}
	dev-libs/kirigami-addons:6
	>=dev-qt/qtlocation-${QTMIN}:6
	>=kde-plasma/plasma-desktop-${KDE_CATV}:6
	>=kde-plasma/plasma-nm-${KDE_CATV}:6
	sys-apps/shadow
	sys-apps/systemd
	sys-auth/polkit
"
BDEPEND="sys-devel/gettext"

# The setup user's autostart entry must not be executable: systemd's
# autostart generator warns about it on every boot until setup completes
# (alarm-aurora's patch). Debian's admin-group patch is not carried: Gentoo,
# like Arch, has wheel.
PATCHES=( "${FILESDIR}"/${P}-tmpfiles-non-executable.patch )

src_configure() {
	local mycmakeargs=( -DBUILD_TESTING=OFF )
	ecm_src_configure
}

pkg_postinst() {
	ecm_pkg_postinst
	# The image enables the wizard; installing or upgrading never does.
	elog "plasma-setup.service is installed disabled; Aurora's KDE image enables it."
}
