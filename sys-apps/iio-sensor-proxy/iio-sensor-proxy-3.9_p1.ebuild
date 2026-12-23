# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
inherit aurora meson systemd udev

MY_PV=${PV%_p*}
DESCRIPTION="IIO sensors to D-Bus proxy, reporting ambient colour temperature (Aurora)"
HOMEPAGE="https://gitlab.freedesktop.org/hadess/iio-sensor-proxy"
# Debian's original tarball of the 3.9 tag, from snapshot.debian.org, which
# keeps it unchanged: GitLab regenerates its tag archives, so their bytes
# drift from a recorded Manifest (the same file, 67842 bytes, was
# GitLab's archive when Debian took it).
SRC_URI+="
	https://snapshot.debian.org/archive/debian/20260322T143240Z/pool/main/i/${PN}/${PN}_${MY_PV}.orig.tar.bz2
		-> ${PN}-${MY_PV}.tar.bz2
"
S="${WORKDIR}/${PN}-${MY_PV}"

LICENSE="GPL-3"
SLOT="0"
KEYWORDS="arm64"
# The integration tests need python-dbusmock and umockdev.
RESTRICT="test"

RDEPEND="
	>=dev-libs/glib-2.76:2
	>=dev-libs/libgudev-237
	sys-auth/polkit
	virtual/libudev
"
DEPEND="${RDEPEND}"
BDEPEND="
	dev-util/gdbus-codegen
	virtual/pkgconfig
"

src_prepare() {
	default
	# The light sensor's colour temperature as the ColorTemperature property
	# (debian-aurora's patch, the same as alarm-aurora's and fedora-aurora's).
	eapply "${AURORA_PACKAGING}"/packages/iio-sensor-proxy/patches/0001-light-report-ambient-colour-temperature.patch
}

src_configure() {
	local emesonargs=(
		-Dsystemdsystemunitdir="$(systemd_get_systemunitdir)"
		-Dudevrulesdir="$(get_udevdir)"/rules.d
		# Qualcomm's Sensor Core, which no Mac has.
		-Dssc-support=disabled
		-Dtests=false
		-Dgtk-tests=false
	)
	meson_src_configure
}

pkg_postinst() {
	udev_reload
}

pkg_postrm() {
	udev_reload
}
