# Copyright 1999-2026 Gentoo Authors
# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

# Gentoo's alsa-utils-1.2.16 with Aurora's alsactl change (debian-aurora's
# alsa-utils 1.2.16-1+aurora1, alarm-aurora's alsa-utils-aurora). The -r1xx
# revisions are Aurora's.

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
VERIFY_SIG_OPENPGP_KEY_PATH=/usr/share/openpgp-keys/alsa.asc
inherit aurora systemd udev verify-sig

DESCRIPTION="Advanced Linux Sound Architecture Utils (alsactl, alsamixer, etc.)"
HOMEPAGE="https://alsa-project.org/wiki/Main_Page"
SRC_URI+="
	https://www.alsa-project.org/files/pub/utils/${P}.tar.bz2
	verify-sig? ( https://www.alsa-project.org/files/pub/utils/${P}.tar.bz2.sig )
"

LICENSE="GPL-2"
SLOT="0.9"
KEYWORDS="arm64"
IUSE="bat doc +libsamplerate ieee1394 +ncurses nls selinux"

DEPEND="
	>=media-libs/alsa-lib-${PV}
	libsamplerate? ( media-libs/libsamplerate )
	ieee1394? ( media-libs/libffado )
	ncurses? ( >=sys-libs/ncurses-5.7-r7:= )
	bat? ( sci-libs/fftw:= )
"
RDEPEND="
	${DEPEND}
	selinux? ( sec-policy/selinux-alsa )
"
BDEPEND="
	virtual/pkgconfig
	doc? ( app-text/xmlto )
	verify-sig? ( sec-keys/openpgp-keys-alsa )
"

PATCHES=(
	"${FILESDIR}"/${PN}-1.1.8-missing_header.patch
	# alsactl leaves a control another process has locked to its owner
	# instead of failing to restore it: the speaker protection daemon locks
	# the speaker amplifier controls.
	"${AURORA_PACKAGING}"/packages/alsa-utils/patches/0001-alsactl-skip-locked-controls.patch
)

src_configure() {
	export ac_cv_lib_ffado_ffado_streaming_init=$(usex ieee1394)

	local myeconfargs=(
		# --disable-alsaconf because it doesn't work with sys-apps/kmod, bug #456214
		--disable-alsaconf
		--disable-maintainer-mode
		--with-asound-state-dir="${EPREFIX}"/var/lib/alsa
		--with-systemdsystemunitdir="$(systemd_get_systemunitdir)"
		--with-udev-rules-dir="${EPREFIX}/$(get_udevdir)"/rules.d
		$(use_enable bat)
		$(use_enable libsamplerate alsaloop)
		$(use_enable ncurses alsamixer)
		$(use_enable nls)
		$(usev !doc '--disable-xmlto')
	)
	econf "${myeconfargs[@]}"
}

src_install() {
	default
	dodoc seq/*/README.*

	newinitd "${FILESDIR}"/alsasound.initd-r8 alsasound
	newconfd "${FILESDIR}"/alsasound.confd-r4 alsasound

	keepdir /var/lib/alsa

	# ALSA lib parser.c:1266:(uc_mgr_scan_master_configs) error: could not
	# scan directory /usr/share/alsa/ucm: No such file or directory
	# alsaucm: unable to obtain card list: No such file or directory
	keepdir /usr/share/alsa/ucm

	find "${ED}" -type f -name '*.la' -delete || die
}

pkg_postinst() {
	udev_reload

	if [[ -z ${REPLACING_VERSIONS} ]] && ! systemd_is_booted ; then
		elog
		elog "To take advantage of the init script, and automate the process of"
		elog "saving and restoring sound-card mixer levels you should"
		elog "add alsasound to the boot runlevel. You can do this as"
		elog "root like so:"
		elog "# rc-update add alsasound boot"
		ewarn
		ewarn "The ALSA core should be built into the kernel or loaded through other"
		ewarn "means. There is no longer any modular auto(un)loading in alsa-utils."
	fi
}

pkg_postrm() {
	udev_reload
}
