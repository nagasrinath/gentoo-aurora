# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

EAPI=8

AURORA_PIN=libva-v4l2-request-avd
AURORA_REPO=libva-v4l2_request
AURORA_COMMIT=50a08c741eb22a7cc155b65d0c06b017fa70e506
AURORA_PACKAGING_COMMIT=f32a4fd83c7795dbf7a95e129fdd17cfba02fd01
inherit aurora meson toolchain-funcs

DESCRIPTION="VA-API driver for the Apple Video Decoder and Encoder (V4L2 request/M2M)"

LICENSE="LGPL-2.1+ MIT"
SLOT="0"
KEYWORDS="arm64"
RESTRICT="test"

RDEPEND="
	media-libs/libva:=
	x11-libs/libdrm
"
DEPEND="
	${RDEPEND}
	>=sys-kernel/linux-headers-6.5
"
BDEPEND="virtual/pkgconfig"

src_configure() {
	local emesonargs=(
		-Dcodec_h264=enabled
		-Dcodec_hevc=enabled
		-Dcodec_vp9=enabled
		-Dcodec_av1=enabled
	)
	meson_src_configure
}

src_install() {
	meson_src_install
	local debian=${AURORA_PACKAGING}/packages/libva-v4l2-request/debian
	# libva loads <render node driver>_drv_video.so; Aurora kernels name the
	# AGX render node's driver "aurora" (drm/asahi) or "aurora-agx" (drm/aurora).
	local driverdir
	driverdir=$($(tc-getPKG_CONFIG) --variable=driverdir libva) || die
	dosym v4l2_request_drv_video.so "${driverdir#${EPREFIX}}"/aurora_drv_video.so
	dosym v4l2_request_drv_video.so "${driverdir#${EPREFIX}}"/aurora-agx_drv_video.so
	insinto /usr/lib/environment.d
	doins "${debian}"/60-aurora-vaapi.conf
	insinto /etc/profile.d
	doins "${debian}"/aurora-vaapi.sh
	dodoc README.md docs/SUPPORT.md
}
