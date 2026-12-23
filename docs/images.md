# Images

```sh
scripts/build-image PROFILE BINHOST [CHANNEL]
```

`PROFILE` is `gentoo-kde`, `gentoo-gnome` or `gentoo-minimal`. `BINHOST` is the signed Aurora binary package repository the image installs Aurora's packages from: a local directory (`scripts/build-package` output), served on loopback, or an https URL. `CHANNEL` (`testing` or `stable`) selects the installed system's feed. In CI, `images.yml` runs the build in a privileged native arm64 container after verifying the attested package snapshot.

## The build

The build follows alarm-aurora's and debian-aurora's `scripts/build-image` step for step:

1. The disk has the same layout as theirs: a GPT image with 4096-byte sectors, a 512 MiB EFI partition, a 1 GiB ext4 `/boot` (an XBOOTLDR partition) and a btrfs root with `root` and `home` subvolumes, compressed with `zstd:1`. It is 10 GiB for minimal and 20 GiB for desktops (theirs are 6 and 16): Gentoo keeps each kernel's module headers in its own slot, the whole linux-firmware tree (2 GiB unpacked) and the repository snapshot, so a kernel update needs more room. Empty space costs nothing in the sparse, compressed payload, and the installer grows the root to the space the owner chooses.
2. Unpack the pinned stage3, install the pinned repository snapshot and this repository, and configure Portage.
3. Install the hardware stack (`sys-apps/aurora-meta`) and the desktop. Configure the locale, the accounts, the units and the display manager.
4. Configure GRUB, the initrd and Stage 2 (`update-aura`).
5. Point Portage at the live feeds, remove everything the build used, and check that the first boot finds nothing left to change.
6. Run `scripts/check-basics.py` on the root.
7. Seal the image with aurora-platform's `images/finalize-image`. Without `AURORA_PLATFORM_SOURCE`, this is the `aurora-firstboot` pin in `sources.json`. With `AURORA_PLATFORM_SOURCE`, it is a local checkout. The build stops unless the finalizer knows the `gentoo-*` profiles.
8. Prepare the CTXR Stage 2 files when aura has no monitor (debian-aurora's `prepare-ctxr-stage2.py`, from its pin), then run `check-basics.py` on the EFI and `/boot` files the installer writes and on the sealed root.
9. Pack `out/<profile>-filesystems.tar.zst` and its `.sha256`.

## Where Gentoo differs

### Base system

- alarm-aurora unpacks the signed Arch Linux ARM root filesystem; debian-aurora bootstraps from a snapshot.debian.org snapshot. Here, Gentoo's arm64 stage3 for the profile is unpacked: `systemd` for minimal and `desktop-systemd` for the desktops, from one weekly release (`images/base.json`). `fetch-base.py` checks the stage3 against the pinned SHA-512, and also against Gentoo's signed DIGESTS, made by Release Engineering's automated key (fingerprint pinned).
- The Gentoo repository is the daily snapshot pinned in `images/base.json`. It is checked against its SHA-512 and against the signature of Gentoo's repository signing key. The installed system syncs it with rsync, verified as Gentoo's default `gentoo.conf` does.
- This repository is cloned into `/var/db/repos/aurora` at the image's commit, with its remote at GitHub. Installed systems sync it with git (`repos.conf/aurora.conf`). The build refuses to run on uncommitted changes, so the commit names exactly what the image carries.

### Packages and the feeds

- Aurora's packages are binary packages built by `scripts/build-package` and signed (gpkg). Portage checks them with Aurora's key, which the build certifies in Portage's keyring (`/etc/portage/gnupg`) with getuto's local key. `sec-keys/openpgp-keys-aurora` does the same on installed systems.
- Gentoo's packages come from Gentoo's signed arm64 binary package host wherever a build matches the profile's USE flags (`--binpkg-respect-use=y`). Where none matches (systemd with `cryptsetup` and `policykit`, NetworkManager, BlueZ), `scripts/build-package` compiles them and Aurora's feed carries them, signed like Aurora's own; anything left is built from the snapshot during the image build.
- Aurora's builds replace Gentoo's where a name is shared. The aurora profile masks `media-libs/mesa::gentoo` (and Gentoo's PipeWire and alsa-utils, whose Aurora builds carry the speaker stack's patches). alarm-aurora gets the same effect by listing `[aurora]` before `[core]`, debian-aurora with an apt pin at 995. After installation the build fails unless Mesa, the kernel, the boot chain, the platform, the firmware and the audio stack come from the aurora repository. It also fails if `asahi-scripts`, a Gentoo distribution kernel or SDDM is installed.
- The hardware stack is `sys-apps/aurora-meta`. Its `kde` and `gnome` flags come from the profile and add each desktop's first-boot pieces (Plasma Setup and Plasma Login, or GNOME Initial Setup, Plymouth and Aurora's theme). Installed systems get new hardware packages through it, as alarm-aurora's and debian-aurora's metapackage dependencies do.
- Portage's downloads, binary packages and build directories are bind-mounted from the builder (sources in `cache/distfiles`), so they never take space in the image.
- At the end the build leaves nothing it used: the loopback feed, its `MAKEOPTS`, downloaded packages and sources, and the temporary build directories. The binary package feed becomes the channel's, `https://aurorasilicon.org/gentoo-aurora/<channel>/arm64`.

### Locale and accounts

- The default locale is `en_US.UTF-8`, generated, in `/etc/locale.conf` (systemd, the display managers) and selected with `eselect locale` (`/etc/env.d/02locale`, for login shells).
- Gentoo has a `wheel` group and `useradd` gives `/bin/bash`, as aurora-firstboot and the desktops' setups expect. `root` is locked. The image has no account, machine ID, hostname, ssh host keys or random seed.
- The local key of Portage's keyring is not part of the sealed image either: the finalizer removes `/etc/portage/gnupg`, so each Mac creates its own (getuto, and `aurora-binhost-trust` for Aurora's key).

### Units

- Gentoo's ebuilds enable no units, and its systemd ships `99-default.preset` (`disable *`), as Arch's does. The image still names every unit it keeps on in a preset (debian-aurora's practice, `aurora-boot`'s `81-aurora-image-enable.preset`), so presets apply in full and the stricter check holds: applying them in enable-only mode, as the first boot does, changes nothing, and no unit is enabled or disabled against its preset. The finalizer runs the same two checks for Gentoo.
- `80-aurora-image.preset` has alarm-aurora's entries with Gentoo's unit names (`sshd.service`, `sshd.socket`).

### Initrd and GRUB

- The initrd is dracut's, with debian-aurora's Aurora modules (`aurora-boot`, `update-aura`, `aurora-firmware`). installkernel (`USE="dracut grub -systemd"`) writes it as `/boot/initramfs-<release>.img`, dracut's own name and Fedora's (Debian's is `initrd.img-<release>`). The finalizer regenerates it with its `aurora-root` module.
- The kernel is installed as the uncompressed EFI stub `Image` at `/boot/vmlinuz-<release>`, as on the other distributions. Gentoo's distribution kernels install `Image.gz` instead, so `sys-kernel/aurora-kernel` calls installkernel itself rather than inheriting `kernel-install.eclass`. Its release is `<version>-aurora<N>`, the name update-aura and `49-aurora-kernel-first.cfg` boot first.
- Gentoo's `grub-mkconfig` reads only `/etc/default/grub`, not `/etc/default/grub.d`. The image appends `aurora-boot`'s loop over `/etc/default/grub.d/*.cfg` to it, so Aurora's drop-ins apply in Debian's order: the console terminal and hidden timeout, MTE on the M5, the Aurora kernel first and `user4k=on`. Gentoo's theme line is removed (the console keeps aura's logo), and so is `GRUB_DISABLE_LINUX_PARTUUID=false`, so `root=` names the filesystem UUID as on the other distributions.
- Gentoo runs `grub-mkconfig` on every kernel installation (installkernel's `91-grub-mkconfig.install`), and a regenerated `grub.cfg` loses aurora-platform's hardening. `aurora-boot`'s `95-aurora-grub.install` runs `aurora-harden-grub --flavor arch` after it, and its `update-grub` does both for the owner's own changes. `update-aura`'s `96-aurora-update-aura.install` then refreshes Stage 2.

### Image checks

`scripts/check-basics.py` is debian-aurora's, read with Gentoo's file names, and Portage replaces apt:

- the locale in `/etc/locale.conf` (and `/etc/env.d/02locale` when it exists);
- `sshd.service` and `sshd.socket`;
- Gentoo's set-user-ID paths (`/usr/lib64/misc/ssh-keysign`, `/usr/libexec/dbus-daemon-launch-helper`);
- the Plasma look check of Debian's desktop-base is gone;
- the GNOME dock check is unchanged; GNOME's own default dock names Epiphany instead of Debian's `firefox-esr.desktop`, so `build-image` puts Firefox's desktop file (`firefox-esr.desktop` for Gentoo's stable ESR) in its place;
- the fingerprint expectations apply only where `pam_fprintd` is installed; the password side of the Touch ID check always applies;
- `portage`: the channel's binary package feed with signature checks, refusal of unsigned packages, every other feed over https, the aurora repository synced from git, the desktop's Aurora profile, Gentoo's Mesa masked, `/etc/default/grub` reading the drop-ins, and no build leftovers.

### Not carried over yet

- The Edge channel and its image proof.
- The Flatpak GL runtime check.
- The checks that the camera filter, keyboard backlight, Wi-Fi firmware and speaker upgrade units are enabled: their packages are not all carried yet ([alarm-parity.md](alarm-parity.md)).

## Installing a local image with the installer

`scripts/installer-test-inputs` is debian-aurora's, with Gentoo's profiles. It turns built images into the inputs of a local installer test build, without Aurora's catalog key:

```sh
scripts/installer-test-inputs --installer ../aurora-installer --output out/installer-test gentoo-kde gentoo-minimal
```

It needs an aurora-installer checkout whose payload scripts know the `gentoo-*` profiles. On a Mac, in the installer's `macOS` directory, `AURORA_DEVELOPER_BUILD=1 AURORA_LOCAL_PAYLOAD_TEST_BUILD=1 Packaging/build-app.sh out/installer-test/release-inputs APP_OUTPUT` builds the app, and `Packaging/build-developer-pkg.sh` packages it. The Gentoo tile is developer-only: Developer mode (Command-D) shows it. Copy `out/installer-test/AuroraInstallerTestPayloads` to `/Users/Shared/AuroraInstallerTestPayloads` on the target Mac (aurora-installer's `docs/private-local-payload-install.md`). Installing changes the Mac's boot policy; arm a verified recovery path first, as the org's hardware safety policy requires.
