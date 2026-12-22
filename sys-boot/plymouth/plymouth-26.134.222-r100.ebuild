# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
inherit aurora meson readme.gentoo-r1 flag-o-matic

# Gentoo's plymouth-24.004.60-r1 ebuild at the release the other Aurora
# distributions build, with their patches.
DESCRIPTION="Graphical boot animation (splash) and logger (Aurora)"
HOMEPAGE="https://gitlab.freedesktop.org/plymouth/plymouth"
SRC_URI+=" https://www.freedesktop.org/software/plymouth/releases/${P}.tar.xz"
S="${WORKDIR}/${P}"

LICENSE="GPL-2+"
SLOT="0"
KEYWORDS="arm64"
IUSE="debug +drm +gtk +pango selinux freetype +udev doc systemd"

BDEPEND="
	virtual/pkgconfig
	doc? (
		app-text/docbook-xsl-stylesheets
		dev-libs/libxslt
	)
"
COMMON_DEPEND="
	dev-libs/libevdev
	>=media-libs/libpng-1.2.16:=
	x11-libs/libxkbcommon
	x11-misc/xkeyboard-config
	drm? ( x11-libs/libdrm )
	freetype? ( media-libs/freetype:2 )
	gtk? (
		dev-libs/glib:2
		x11-libs/cairo
		>=x11-libs/gtk+-3.14:3[X]
	)
	pango? (
		x11-libs/cairo
		>=x11-libs/pango-1.21[X]
	)
	systemd? ( sys-apps/systemd )
	udev? ( virtual/libudev )
"
DEPEND="${COMMON_DEPEND}
	elibc_musl? ( sys-libs/rpmatch-standalone )
	pango? ( x11-base/xorg-proto )
"
RDEPEND="${COMMON_DEPEND}
	selinux? ( sec-policy/selinux-plymouthd )
	udev? ( virtual/udev )
"

DOC_CONTENTS="
	Follow the following instructions to set up Plymouth:\n
	https://wiki.gentoo.org/wiki/Plymouth#Configuration
"

src_unpack() {
	unpack "${P}.tar.xz" "debian-aurora-${AURORA_PACKAGING_COMMIT}.tar.gz"
}

src_prepare() {
	use elibc_musl && append-ldflags -lrpmatch
	# debian-aurora's patches, in alarm-aurora's order; the plymouth-start
	# unit change is alarm-aurora's, which applies to upstream's unit
	# (debian-aurora's is rebased onto Debian's).
	local patches="${AURORA_PACKAGING}/packages/plymouth/patches"
	PATCHES=(
		"${patches}"/0001-ply-device-manager-fix-default-XKB-keymap-fallback-o.patch
		"${patches}"/0002-ply-device-manager-Fix-race-in-fb_device_has_drm_dev.patch
		"${patches}"/0003-ply-terminal-Keep-terminal-input-nonblocking.patch
		"${FILESDIR}"/${P}-start-without-coldplug.patch
		"${patches}"/0005-Fix-splash-keyboard-lifetime.patch
		"${patches}"/0006-drm-Reset-inherited-HDR-connector-state-before-SDR.patch
		"${patches}"/0007-drm-Flush-only-the-damaged-areas.patch
	)
	default
}

src_configure() {
	local emesonargs=(
		--localstatedir "${EPREFIX}"/var
		$(meson_feature gtk)
		$(meson_feature freetype)
		$(meson_feature pango)
		$(meson_feature udev)
		$(meson_use drm)
		$(meson_use systemd systemd-integration)
		$(meson_use doc docs)
		$(meson_use debug tracing)
	)
	meson_src_configure
}

src_install() {
	meson_src_install
	# Gentoo's ebuild adds its logo as spinfinity's header image; Aurora boots
	# its own theme (sys-boot/plymouth-theme-aurora), so the header link,
	# which would dangle without it, goes.
	rm -f "${ED}"/usr/share/plymouth/themes/spinfinity/header-image.png || die
	# /var/spool/plymouth/boot.log is linked to the boot log when there are
	# errors; nothing creates the directory at runtime.
	keepdir /var/spool/plymouth
	# /var/lib/plymouth and /run/plymouth are created at runtime.
	rm -rf "${ED}"/var/lib "${ED}"/run || die
	readme.gentoo_create_doc
}

pkg_postinst() {
	readme.gentoo_print_elog
}
