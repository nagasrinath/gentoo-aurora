# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit cmake

DESCRIPTION="Apple's LZFSE compression library and command line tool"
HOMEPAGE="https://github.com/lzfse/lzfse"
SRC_URI="https://github.com/lzfse/lzfse/archive/refs/tags/lzfse-${PV}.tar.gz"
S="${WORKDIR}/lzfse-lzfse-${PV}"

LICENSE="BSD"
SLOT="0"
KEYWORDS="arm64"
IUSE="test"
RESTRICT="!test? ( test )"

src_configure() {
	local mycmakeargs=(
		-DLZFSE_BUNDLE_MODE=OFF
		-DLZFSE_DISABLE_TESTS=$(usex test OFF ON)
	)
	cmake_src_configure
}
