# gentoo-aurora

Gentoo packages and images for Aurora Linux on Apple Silicon Macs: the Gentoo producer beside [alarm-aurora](https://github.com/aurora-silicon/alarm-aurora) (Arch Linux ARM), [debian-aurora](https://github.com/aurora-silicon/debian-aurora), fedora-aurora and nixos-aurora. It builds the same pinned Aurora sources package for package, and its images follow alarm-aurora's and debian-aurora's step for step. The images are KDE Plasma, GNOME and minimal (`gentoo-kde`, `gentoo-gnome`, `gentoo-minimal`), on systemd. They reach the native [Aurora installer](https://github.com/aurora-silicon/aurora-installer) through the same contract as the other producers: aurora-distributions' `build-payload.yml` turns an attested image build into a signed payload.

The installer would offer them as "Aurora, based on Gentoo". The product is Aurora, and "based on Gentoo" describes it; Gentoo's name and logo guidelines decide whether more may be said or shown.

## Status

Not yet in any installer channel. The repository builds Aurora's boot chain, kernel, platform, firmware and audio packages from their pins, and seals images with aurora-platform's finalizer. What still stands between it and a Nightly profile:

- aurora-platform's finalizer learns the `gentoo-*` profiles (a branch carrying it is prepared; until it is merged and pinned, `AURORA_PLATFORM_SOURCE` points at a checkout with it).
- The installer and aurora-distributions list the profiles: `Gentoo.swift` at `.developerOnly`, the payload scripts' profile lists, `PROFILE_OWNERS` and a `profile-builds.json` row.
- Aurora's Owners create the production binary package key (`keys/aurora-gentoo-binhost.asc`) and the `binhost-signing` environment, and serve the signed feed at `https://aurorasilicon.org/gentoo-aurora/<channel>/arm64`.
- The packages [docs/alarm-parity.md](docs/alarm-parity.md) lists as not carried yet, above all the Secure Enclave and Touch ID stack.
- Hardware qualification: no Gentoo installation has booted a Mac yet. The [Hardware Validation Board](https://github.com/aurora-silicon/hardware-validation) records each Mac once it has.

## Using an installed system

An installed system takes Aurora's packages from the signed binary package feed of its channel, `https://aurorasilicon.org/gentoo-aurora/<channel>/arm64` (`/etc/portage/binrepos.conf/aurora.conf`), and this repository's ebuilds and profiles from git (`/etc/portage/repos.conf/aurora.conf`). Gentoo's own packages come from Gentoo's signed arm64 binary package host, and are built from source where it has none. Portage refuses unsigned binary packages (`FEATURES=binpkg-request-signature`); `sec-keys/openpgp-keys-aurora` makes it trust Aurora's key. Update as on any Gentoo system:

```sh
sudo emaint sync --auto
sudo emerge --ask --update --deep --newuse @world
```

The profile is `aurora:aurora/<desktop>`, on top of Gentoo's arm64 23.0 systemd profile or its Plasma or GNOME desktop profile. It masks Gentoo's Mesa (Aurora's has the asahi and Borealis drivers), sets `VIDEO_CARDS=asahi` and makes installkernel install each kernel the way aurora-platform expects. A kernel update runs dracut and grub-mkconfig through installkernel. Two Aurora plugins then follow: one keeps GRUB's lookups on the startup disk, and update-aura stages the new Stage 2 trial. aura and U-Boot updates run update-aura themselves. After editing `/etc/default/grub`, run `update-grub` rather than `grub-mkconfig` alone; it does both.

## Layout

The repository is a Portage repository (`aurora`) with the build and check tooling beside it.

| Path | What |
| --- | --- |
| `<category>/<package>/` | Ebuilds ([docs/packaging.md](docs/packaging.md)) |
| `eclass/aurora.eclass` | Pinned Aurora sources, debian-aurora's shared packaging files and the pinned Rust toolchain |
| `profiles/aurora/{base,minimal,kde,gnome}` | The installation profiles |
| `sources.json` | Pinned upstream revisions, the same as alarm-aurora's and debian-aurora's, plus the debian-aurora packaging pin |
| `images/base.json` | The Gentoo arm64 stage3s, the repository snapshot and the release keys the images and package builds start from |
| `scripts/fetch-base.py` | Fetches and verifies the pinned base (SHA-512 and Gentoo's signatures) |
| `scripts/build-package` | Builds Aurora's binary packages in a clean build root from the base |
| `scripts/sign-binhost` | Signs a binary package repository again (the production key) and indexes it |
| `scripts/build-image` | Builds and seals an image for the installer ([docs/images.md](docs/images.md)) |
| `scripts/check-basics.py` | The checks every image must pass before it is sealed |
| `scripts/check-overlay.py` | Every ebuild builds what `sources.json` pins |
| `scripts/cargo-crates.py` | The `CRATES` of an ebuild from `Cargo.lock` files |
| `scripts/installer-test-inputs` | Local installer test inputs from built images, signed with a local test key |

## Building packages

On native arm64 Linux, as root, with `gpg`, `gpgv`, `git`, `curl`, `xz` and `python3` (3.11 or newer):

```sh
scripts/dev-signing-key                       # once: a local signing key, never committed
scripts/build-package sys-boot/aura           # one package, from source
scripts/build-package --profile kde --all     # every package, for the KDE profile
```

Packages are built in `cache/buildroot/<profile>`, a clean root from the pinned stage3 and repository snapshot, with this repository mounted read-only. They are signed with the development key and collected in `out/binpkgs`, a binary package repository with its `Packages` index. It also holds the Gentoo packages the build had to compile because Gentoo's binary package host has no build with the Aurora profile's flags (systemd with `cryptsetup` and `policykit`, for one), so images and installed systems reuse them instead of compiling them again. Builds fetch no network sources besides their pinned archives: Rust crates are listed in the ebuilds, and the pinned Rust release comes from rust-lang.org's archives.

## Building an image

An image needs a disposable, privileged, native arm64 builder (the build loop-mounts the image and runs as root) with `btrfs-progs`, `dosfstools`, `e2fsprogs`, `fdisk`, `git`, `gnupg`, `gpgv`, `curl`, `xz`, `zstd` and `python3`. It installs from a signed Aurora binary package repository:

```sh
sudo AURORA_BINHOST_KEY=$PWD/cache/dev-signing/aurora-gentoo-development.asc \
  AURORA_PLATFORM_SOURCE=/path/to/aurora-platform \
  scripts/build-image gentoo-kde out/binpkgs testing
```

- The image carries this repository at its current commit, so commit first.
- `AURORA_BINHOST_KEY` is the key Portage checks Aurora's packages with. It defaults to the production key.
- `AURORA_PLATFORM_SOURCE` is a local aurora-platform checkout whose finalizer knows the `gentoo-*` profiles. It is needed while the pin in `sources.json` lacks that support.
- The binary package repository may also be an https URL.
- The result is `out/gentoo-kde-filesystems.tar.zst` (with its `.sha256`) and `out/gentoo-kde-installer/`, the files the installer writes.

## Checks

```sh
python3 -m unittest discover -s tests
python3 scripts/check-overlay.py
pkgcheck scan --keywords=-ProfileError,-UnknownCategoryDirs,-NonsolvableDepsInDev,-NonsolvableDepsInStable \
  --profiles aurora/minimal,aurora/kde,aurora/gnome
scripts/check-resolution        # on a Gentoo system with this repository as "aurora"
```

pkgcore cannot parse the repository atoms in `profiles/aurora/base/package.mask` (`media-libs/mesa::gentoo` and the speaker stack's), which Portage honours. They are what keep Gentoo's builds from replacing Aurora's on an update, so pkgcheck skips that result and `check-overlay.py` checks the files instead. pkgcore also ignores the profiles' `package.accept_keywords`, so its dependency checks are replaced by `check-resolution`, which resolves each image's packages (`images/packages.json`) with Portage itself.

## Licence

Scripts and Aurora's own files are MIT ([LICENSE](LICENSE)). Ebuilds and the eclass are GPL-2, as Gentoo's are; several derive from Gentoo's.
