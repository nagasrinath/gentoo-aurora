# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
# hashlib.file_digest: Python 3.11.
PYTHON_COMPAT=( python3_{11..14} )
inherit aurora python-single-r1 systemd udev

MY_PV=${PV%_p*}
DESCRIPTION="Apple Silicon maintenance scripts with Aurora's Stage 2 updater"
HOMEPAGE="
	https://github.com/aurora-silicon/debian-aurora
	https://github.com/asahi-alarm/asahi-scripts
"
SRC_URI+="
	https://github.com/asahi-alarm/asahi-scripts/archive/refs/tags/${MY_PV}.tar.gz
		-> asahi-scripts-${MY_PV}.tar.gz
"
S="${WORKDIR}/asahi-scripts-${MY_PV}"
AURORA_DEBIAN="${AURORA_PACKAGING}/packages/update-aura/debian"

LICENSE="MIT"
SLOT="0"
KEYWORDS="arm64"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"

RDEPEND="
	${PYTHON_DEPS}
	!sys-apps/asahi-scripts
	app-shells/bash
	sys-apps/dtc
	app-arch/gzip
	sys-apps/util-linux
"

src_prepare() {
	default
	# The updater takes Gentoo's adapter of the shared bootchain, run by the
	# selected Python.
	local script
	for script in update-aura.sh aurora-stage2-commit; do
		sed -E -e 's#/usr/libexec/aurora/bootchain_debian\.py#/usr/libexec/aurora/bootchain_gentoo.py#' \
			-e "s#(^|[[:space:]])python3 #\1${EPYTHON} #" \
			"${AURORA_DEBIAN}/${script}" > "${T}/${script%.sh}" || die
		grep -q bootchain_gentoo.py "${T}/${script%.sh}" ||
			die "${script} no longer names bootchain_debian.py"
		! grep -Eq '(^|[[:space:]])python3 ' "${T}/${script%.sh}" ||
			die "${script} still runs python3"
	done
}

src_compile() {
	emake PREFIX=/usr all
}

src_test() {
	cd "${AURORA_DEBIAN}" || die
	"${EPYTHON}" -m unittest -q test_bootchain test_bootchain_debian || die
}

src_install() {
	emake PREFIX=/usr DESTDIR="${D}" install install-dracut install-udev-hwdb

	# debian-aurora's Aurora names for upstream's functions.sh and dracut
	# modules: ":: Aurora:" messages and the aurora,efi-system-partition
	# lookup with the asahi one as fallback.
	insinto /usr/share/aurora-vendor-firmware
	doins "${AURORA_DEBIAN}"/functions.sh
	rm "${ED}"/usr/share/asahi-scripts/functions.sh || die
	dosym ../aurora-vendor-firmware/functions.sh /usr/share/asahi-scripts/functions.sh
	rm "${ED}"/usr/lib/dracut/dracut.conf.d/10-asahi.conf || die
	insinto /usr/lib/dracut/dracut.conf.d
	doins "${AURORA_DEBIAN}"/10-aurora-vendor-firmware.conf
	mv "${ED}"/usr/lib/dracut/modules.d/91kernel-modules-{asahi,aurora} || die
	rm -r "${ED}"/usr/lib/dracut/modules.d/99asahi-firmware || die
	exeinto /usr/lib/dracut/modules.d/99aurora-firmware
	newexe "${AURORA_DEBIAN}"/99aurora-firmware-module-setup.sh module-setup.sh
	doexe "${AURORA_DEBIAN}"/load-aurora-firmware.sh "${AURORA_DEBIAN}"/install-aurora-firmware.sh
	exeinto /usr/lib/dracut/modules.d/99asahi-firmware
	newexe "${AURORA_DEBIAN}"/99asahi-firmware-compat-module-setup.sh module-setup.sh

	# Aurora's trial-then-commit updater replaces the tag's update-m1n1;
	# aurora-diag replaces asahi-diagnose, and asahi-fwupdate calls
	# asahi-fwextract, which Aurora does not ship.
	rm "${ED}"/usr/bin/{asahi-diagnose,asahi-fwupdate,update-m1n1} || die
	mv "${ED}"/usr/lib/udev/hwdb.d/65-autosuspend-override-{asahi,aurora}-sdhci.hwdb || die
	dobin "${T}"/update-aura
	# LEGACY-ASAHI(2027-02-28): keep the update-m1n1 alias.
	dosym update-aura /usr/bin/update-m1n1

	insinto /usr/libexec/aurora
	doins "${AURORA_DEBIAN}"/bootchain.py "${AURORA_DEBIAN}"/bootchain_debian.py
	doins "${FILESDIR}"/bootchain_gentoo.py
	python_fix_shebang "${ED}"/usr/libexec/aurora
	exeinto /usr/libexec/aurora
	doexe "${T}"/aurora-stage2-commit
	systemd_dounit "${AURORA_DEBIAN}"/aurora-stage2-{commit.service,guard.service,guard.timer}
	aurora_preset "${AURORA_DEBIAN}"/90-aurora-stage2.preset
	# aurora-secboot stage1 build --enforce looks for this marker.
	insinto /usr/share/aurora
	newins - stage2-sign-hook < /dev/null

	# Kernel installations refresh Stage 2 (after GRUB's plugins); aura and
	# U-Boot updates run update-aura from their own pkg_postinst.
	exeinto /usr/lib/kernel/postinst.d
	doexe "${FILESDIR}"/96-aurora-update-aura.install
	# Boot Aurora's newest kernel by default even beside a higher-versioned
	# kernel of another flavour; bootchain_debian.py selects the same kernel.
	insinto /etc/default/grub.d
	doins "${AURORA_DEBIAN}"/49-aurora-kernel-first.cfg
}

pkg_postinst() {
	udev_reload
	aurora_apply_presets aurora-stage2-commit.service aurora-stage2-guard.timer
	if [[ -z ${ROOT} && -f /boot/grub/grub.cfg ]] && type -P update-grub >/dev/null; then
		update-grub || ewarn "update-grub failed; the boot menu is unchanged"
	fi
}

pkg_postrm() {
	udev_reload
}
