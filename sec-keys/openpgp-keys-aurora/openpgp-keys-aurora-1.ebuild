# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="OpenPGP keys of Aurora Silicon's Gentoo binary packages"
HOMEPAGE="https://github.com/aurora-silicon/gentoo-aurora"
S="${WORKDIR}"

LICENSE="public-domain"
SLOT="0"
KEYWORDS="arm64"

RDEPEND="
	app-crypt/gnupg
	app-portage/getuto
"

src_install() {
	# The production key (aurora-gentoo-binhost.asc) is committed when Aurora's
	# Owners create it; until then only a local build carries
	# scripts/dev-signing-key's development key, which publication refuses.
	local key found=
	insinto /usr/share/openpgp-keys/aurora-gentoo
	for key in "${FILESDIR}"/*.asc; do
		[[ -f ${key} ]] || continue
		doins "${key}"
		found=1
	done
	[[ -n ${found} ]] || die "No Aurora binary package key in ${FILESDIR}"
	exeinto /usr/libexec/aurora
	doexe "${FILESDIR}"/aurora-binhost-trust
}

pkg_postinst() {
	if [[ -z ${ROOT} ]]; then
		"${EROOT}"/usr/libexec/aurora/aurora-binhost-trust ||
			ewarn "Portage does not trust Aurora's binary package key yet; run /usr/libexec/aurora/aurora-binhost-trust"
	fi
}
