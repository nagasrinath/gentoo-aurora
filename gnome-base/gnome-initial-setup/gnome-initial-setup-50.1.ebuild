# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit gnome.org gnome2-utils meson xdg

DESCRIPTION="GNOME's first-run setup, which creates the owner account at first boot"
HOMEPAGE="https://gitlab.gnome.org/GNOME/gnome-initial-setup"

LICENSE="GPL-2+"
SLOT="0"
KEYWORDS="arm64"
IUSE="ibus webkit"

# Parental controls need malcontent, which Gentoo does not package.
RDEPEND="
	>=dev-libs/glib-2.64:2
	>=gui-libs/gtk-4.17:4
	>=gui-libs/libadwaita-1.2:1
	>=net-misc/networkmanager-1.2
	net-libs/libnma
	>=sys-auth/polkit-0.103
	sys-apps/accountsservice
	sci-geosciences/geocode-glib:2
	gnome-base/gnome-desktop:4=
	>=gnome-base/gsettings-desktop-schemas-3.37.1
	media-libs/fontconfig
	>=gnome-base/gdm-3.8.3
	dev-libs/libgweather:4=
	>=app-misc/geoclue-2.6.0:2.0
	>=x11-libs/pango-1.32.5
	dev-libs/json-glib
	app-crypt/mit-krb5
	>=app-crypt/libsecret-0.18.8
	dev-libs/libpwquality
	ibus? ( >=app-i18n/ibus-1.4.99 )
	webkit? ( net-libs/webkit-gtk:6 )
"
DEPEND="${RDEPEND}"
BDEPEND="
	dev-util/gdbus-codegen
	dev-util/glib-utils
	>=sys-devel/gettext-0.19.8
	virtual/pkgconfig
"

src_configure() {
	local emesonargs=(
		$(meson_feature ibus)
		$(meson_feature webkit webkitgtk)
		-Dparental_controls=disabled
	)
	meson_src_configure
}

pkg_postinst() {
	xdg_pkg_postinst
	gnome2_schemas_update
	# The gnome-initial-setup group of the setup session's dynamic user.
	systemd-sysusers --root="${EROOT:-/}" gnome-initial-setup.conf ||
		ewarn "Could not create the gnome-initial-setup group"
}

pkg_postrm() {
	xdg_pkg_postrm
	gnome2_schemas_update
}
