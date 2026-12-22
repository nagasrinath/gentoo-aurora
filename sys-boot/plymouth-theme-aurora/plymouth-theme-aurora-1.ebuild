# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora python-any-r1

DESCRIPTION="Aurora boot splash"
HOMEPAGE="https://github.com/aurora-silicon/debian-aurora"
S="${AURORA_PACKAGING}/packages/plymouth-theme-aurora"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"
IUSE="test"
RESTRICT="!test? ( test )"

# The theme is alarm-aurora's, byte for byte, with fedora-aurora's dracut
# module for the initramfs (debian-aurora's plymouth-theme-aurora).
RDEPEND="
	media-fonts/cantarell
	>=sys-boot/plymouth-26.134.222-r100
"
BDEPEND="test? ( ${PYTHON_DEPS} )"

pkg_setup() {
	use test && python-any-r1_pkg_setup
}

src_test() {
	"${EPYTHON}" test_geometry.py . || die
}

src_install() {
	insinto /usr/share/plymouth/themes/aurora
	# The logos are byte-identical to aura's data/aurora_128.png and
	# aurora_256.png.
	doins aurora.plymouth aurora.script aurora-logo-128.png aurora-logo-256.png
	exeinto /usr/libexec
	doexe aurora-plymouth
	insinto /usr/lib/systemd/system/plymouth-start.service.d
	doins aurora-plymouth.conf
	exeinto /usr/lib/dracut/modules.d/96aurora-plymouth
	doexe dracut/module-setup.sh dracut/prepare.sh
}

AURORA_PLYMOUTH_MARK='# Set by plymouth-theme-aurora, which draws in device pixels'

pkg_postinst() {
	local conf=${EROOT}/etc/plymouth/plymouthd.conf
	[[ -z ${ROOT} ]] && type -P plymouth-set-default-theme >/dev/null || return 0
	# Make Aurora the splash unless the owner already chose a theme.
	if ! grep -qs '^[[:space:]]*Theme[[:space:]]*=' "${conf}"; then
		plymouth-set-default-theme aurora || ewarn "Could not make aurora the Plymouth theme"
	fi
	# The theme draws in device pixels, so the logo matches aura's to the
	# pixel; Plymouth's own 2x scale on Retina panels would double it. An
	# owner's own DeviceScale wins.
	if [[ $(plymouth-set-default-theme 2>/dev/null) == aurora ]] &&
		! grep -qs '^[[:space:]]*DeviceScale[[:space:]]*=' "${conf}"; then
		sed -i "/^[[:space:]]*\[Daemon\][[:space:]]*\$/a ${AURORA_PLYMOUTH_MARK}\nDeviceScale=1" "${conf}" || die
	fi
	elog "The splash runs from the initramfs, which holds its own copy of the theme:"
	elog "rebuild it (dracut --regenerate-all --force) for a change to reach the next boot."
}

pkg_postrm() {
	[[ -z ${REPLACED_BY_VERSION} && -z ${ROOT} ]] || return 0
	local conf=${EROOT}/etc/plymouth/plymouthd.conf
	sed -i "/^${AURORA_PLYMOUTH_MARK}\$/{N;/\nDeviceScale=1\$/d}" "${conf}" 2>/dev/null
	if type -P plymouth-set-default-theme >/dev/null &&
		[[ $(plymouth-set-default-theme 2>/dev/null) == aurora ]]; then
		plymouth-set-default-theme --reset
	fi
}
