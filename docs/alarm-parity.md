# alarm-aurora parity

Every package alarm-aurora builds, and its Gentoo counterpart. A counterpart is an ebuild in this repository (an Aurora build), Gentoo's own package where alarm-aurora only packages what Arch Linux ARM lacks and changes nothing, or nothing yet. debian-aurora's [alarm-parity.md](https://github.com/aurora-silicon/debian-aurora/blob/main/docs/alarm-parity.md) is the model; its recipes are the reference for what each package installs.

Status:
- **built**: the ebuild builds and installs in a clean `aurora:aurora/<profile>` build root on arm64.
- **gentoo**: Gentoo's package is used unchanged.
- **not yet**: no counterpart yet. The image does without it, and the note says what that costs.

## Boot chain, kernel and platform

| alarm-aurora | Gentoo | Status |
| --- | --- | --- |
| linux-aurora (+headers) | sys-kernel/aurora-kernel (headers in `/usr/src/linux-<release>`) | built: LLVM 23, Rust 1.99.0 and the private bindgen, offline; apfs.ko signed and indexed |
| aurora-userpages | sys-apps/aurora-userpages | built |
| aura | sys-boot/aura | built: Stage 1 binaries checked against the release digests |
| uboot-aurora | sys-boot/uboot-aurora | built: version from the source commit's time, as on Debian |
| update-aura | sys-boot/update-aura | built: debian-aurora's updater and `bootchain_debian.py`, with `bootchain_gentoo.py` for Portage's refusal |
| aurora-boot | sys-boot/aurora-boot | built: debian-aurora's dracut modules, Gentoo presets, GRUB drop-ins, installkernel plugin |
| aurora-firmware | sys-firmware/aurora-firmware | built |
| aurora-firstboot, aurora-power-budget, aurora-gamemode, aurora-secboot | sys-apps/aurora-platform (USE `cec`, `gamemode`, `secboot`) | built |
| aurora-cec | sys-apps/aurora-platform[cec] | built |
| aurora-keyring | sec-keys/openpgp-keys-aurora | written; the production key is not created yet |
| aurora-neo-platform-config, aurora-m5-platform-config | — | not yet: the MacBook Neo's and the M5's platform configuration |
| aurora-upgrade (aurora-stub-tools) | — | not yet: in-place Stage 1 stub upgrades from Linux |

## Graphics, video and x86 compatibility

| alarm-aurora | Gentoo | Status |
| --- | --- | --- |
| mesa-aurora (+vulkan) | media-libs/mesa-27.0.0_pre20261220 and dev-util/mesa_clc (::aurora; Gentoo's masked) | built: the asahi Gallium driver and Borealis (`libvulkan_aurora.so`); with Gentoo's default `USE=llvm` the GL driver links LLVM and Borealis links SPIRV-Tools, which alarm-aurora's and debian-aurora's native builds avoid |
| libva-v4l2-request-avd | media-libs/libva-v4l2-request | built: driver aliases in libva's directory, no global override |
| avd-fw | sys-firmware/avd-fw | built: the images match the shared hash manifest |
| mesa-aurora-fex-guest, aurora-flatpak-gl, fex-emu, aurora-steam-native, aurora-proton | — | not yet: x86-64 programs, Steam and Flatpak GL |

## Audio and speaker safety

| alarm-aurora | Gentoo | Status |
| --- | --- | --- |
| alsa-ucm-conf-aurora | media-libs/alsa-ucm-conf-aurora | built |
| aurora-audio | media-libs/aurora-audio | built: no Asahi speaker graph, FIR or volume lock is installed (the build fails if one is) |
| speakerguardd-v2 | media-sound/speakerguardd-v2 | built: needs `media-video/pipewire[aurora-speaker-graph]`, which only Aurora's PipeWire has |
| aurora-speaker-upgrade | media-sound/aurora-speaker-upgrade | built |
| pipewire | media-video/pipewire-1.6.12-r100 | built: Gentoo's ebuild with debian-aurora's 18 patches |
| alsa-utils-aurora | media-sound/alsa-utils-1.2.16-r100 | built |
| lsp-plugins-lv2 | media-libs/lsp-plugins-1.2.37-r100 | built |
| bankstown | media-libs/bankstown-lv2 | built |
| triforce-lv2 | media-libs/triforce-lv2 | built |
| lzfse | app-arch/lzfse | built |
| aurora-audio-legacy-speakers, speakersafetyd | — | not carried, by design: Gentoo never shipped a legacy speaker stack, so there is nothing to opt back into. `aurora-speaker-stack select speakersafetyd` refuses on Gentoo |

Without a running protection daemon the kernel keeps the speakers at their safe level, so a Mac whose tuning fails the self-check stays at that floor, as on the other distributions.

## Desktops

| alarm-aurora | Gentoo | Status |
| --- | --- | --- |
| plasma-login-manager | kde-plasma/plasma-login-manager-6.7.6 (::aurora) | built: Gentoo's 6.8.4 ebuild at the release that matches Plasma 6.7 on arm64 |
| plasma-setup | kde-plasma/plasma-setup | built (Gentoo has none) |
| gnome-initial-setup | gnome-base/gnome-initial-setup | built (Gentoo has none); no parental controls, as Gentoo has no malcontent |
| iio-sensor-proxy-aurora | sys-apps/iio-sensor-proxy | built (Gentoo has none): 3.9 with debian-aurora's colour-temperature patch |
| plymouth | sys-boot/plymouth-26.134.222-r100 (Gentoo's masked) | built: the release and patches the other distributions carry, which the Aurora theme needs (Gentoo has 22.02 and 24.004) |
| plymouth-theme-aurora | sys-boot/plymouth-theme-aurora | built |
| aurora-logos | x11-themes/aurora-logos | built |
| aurora-system-fixes | sys-apps/aurora-system-fixes | built: without the Chromium VA-API file (Gentoo has no Chromium package) and the regulatory.db alternatives switch; the panel-nits, nvram and btsync dependencies wait for those packages |
| kwin-aurora, mutter-aurora, gnome-shell-aurora, gnome-settings-daemon-aurora, gnome-control-center-aurora, aurora-gnome-topbar, plasma-desktop (trackpad) | — | not yet: Gentoo's KWin, Mutter and GNOME are used unchanged, without Aurora's display and trackpad patches |
| upower-aurora, power-profiles-daemon | — | not yet: Gentoo's are used |
| libinput | — | not yet: Gentoo's is used |

## Secure Enclave, Touch ID and device services

| alarm-aurora | Gentoo | Status |
| --- | --- | --- |
| aurora-sep, aurora-sep-luks, aurora-sep-sk, aurora-fido, aurora-touchid-rearm | — | not yet: the disk password stays a LUKS passphrase (aurora-firstboot's passphrase path), and there is no Touch ID. aurora-sep's logind drop-in (the power button suspends on a short press) is installed by sys-boot/aurora-boot meanwhile |
| libfprint-aurora, fprintd-aurora | — | not yet |
| aurora-xart, aurora-bless (+nvram, btsync, panel-nits), aurora-diag | — | not yet |
| aurora-kbd-light, aurora-camera-denoise, aurora-wifi-firmware | — | not yet: the keyboard backlight does not follow the light sensor, and the camera has no denoise filter. Wi-Fi firmware comes from the installer's extraction only; there is no follow-up when macOS changes |

## Networking and applications

| alarm-aurora | Gentoo | Status |
| --- | --- | --- |
| networkmanager-aurora, iwd-aurora | — | not yet: Gentoo's NetworkManager with wpa_supplicant |
| firefox | www-client/firefox | gentoo (Gentoo's arm64 binary package) |
| ffmpeg, gst-plugins-good (ProRes) | — | not yet |
| qemu-user-static | — | not yet |
