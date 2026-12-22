# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
inherit aurora desktop xdg-utils

DESCRIPTION="Aurora desktop icons and Plasma distribution artwork"
HOMEPAGE="https://github.com/aurora-silicon/debian-aurora"
S="${AURORA_PACKAGING}/packages/aurora-logos"

# The images are alarm-aurora's, byte for byte; provenance.json names their
# fedora-aurora origin.
LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"

RDEPEND="x11-themes/hicolor-icon-theme"

src_install() {
	local size
	for size in 16 22 24 32 48 64 96 128 256 512; do
		newicon -s "${size}" "AuroraLogo-${size}.png" aurora-logo-icon.png
		newicon -s "${size}" -c places "AuroraLogo-${size}.png" start-here.png
	done
	insinto /usr/share/pixmaps
	newins AuroraLogo-256.png system-logo-white.png
	# About this System names the system "Aurora, based on Gentoo".
	insinto /etc/xdg
	doins "${FILESDIR}"/kcm-about-distrorc
	dodoc provenance.json
}

pkg_postinst() {
	xdg_icon_cache_update
}

pkg_postrm() {
	xdg_icon_cache_update
}
