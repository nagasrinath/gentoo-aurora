# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

CRATES="
	biquad@0.4.2
	libm@0.1.4
	lv2-atom@2.0.0
	lv2-core-derive@2.1.1
	lv2-core@3.0.0
	lv2-midi@1.2.0
	lv2-sys@2.0.0
	lv2-units@0.1.3
	lv2-urid@2.1.0
	lv2@0.6.0
	proc-macro2@1.0.69
	quote@1.0.33
	syn@1.0.109
	unicode-ident@1.0.12
	urid-derive@0.1.1
	urid@0.1.0
	wmidi@3.1.0
"

RUST_MIN_VER="1.71.1"
inherit cargo

# sources.json's bankstown pin (alarm-aurora and debian-aurora build it).
BANKSTOWN_COMMIT=8e6f96f06d0e51c2a1dc513cf2fdf57ab32a2a64
DESCRIPTION="Barebones, fast LV2 bass enhancement plugin"
HOMEPAGE="https://github.com/chadmed/bankstown"
SRC_URI="
	https://codeload.github.com/chadmed/bankstown/tar.gz/${BANKSTOWN_COMMIT}
		-> bankstown-${BANKSTOWN_COMMIT}.tar.gz
	${CARGO_CRATE_URIS}
"
S="${WORKDIR}/bankstown-${BANKSTOWN_COMMIT}"

LICENSE="MIT"
# Dependent crate licenses
LICENSE+=" Apache-2.0 MIT Unicode-DFS-2016"
SLOT="0"
KEYWORDS="arm64"

QA_FLAGS_IGNORED="usr/lib.*/lv2/bankstown.lv2/bankstown.so"

src_install() {
	local lv2="/usr/$(get_libdir)/lv2/bankstown.lv2"
	exeinto "${lv2}"
	newexe "$(cargo_target_dir)"/libbankstown.so bankstown.so
	insinto "${lv2}"
	doins bankstown.ttl manifest.ttl
	einstalldocs
}
