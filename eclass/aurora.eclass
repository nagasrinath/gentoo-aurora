# Copyright 2026 Aurora Silicon
# Distributed under the terms of the GNU General Public License v2

# @ECLASS: aurora.eclass
# @MAINTAINER:
# Aurora Silicon <noreply@aurorasilicon.org>
# @SUPPORTED_EAPIS: 8
# @BLURB: Pinned Aurora Silicon sources and shared packaging files
# @DESCRIPTION:
# Aurora's distribution producers (alarm-aurora, debian-aurora, fedora-aurora,
# nixos-aurora) build the same pinned revisions, recorded in each producer's
# sources.json. An ebuild names its pin with AURORA_PIN and the commit with
# AURORA_COMMIT; scripts/check-overlay.py fails when the two disagree with
# this repository's sources.json.
#
# Files that are Aurora packaging rather than upstream source (dracut
# modules, presets, the shared Stage 2 updater) come byte for byte from
# debian-aurora at AURORA_PACKAGING_COMMIT, the "debian-aurora" pin, so every
# producer installs the same files. AURORA_PACKAGING points at its unpacked
# tree.
#
# @EXAMPLE:
# @CODE
# AURORA_PIN=aura
# AURORA_REPO=aura
# AURORA_COMMIT=0941b16483614897eaa40525ea19d15421e9be48
# inherit aurora
# @CODE

case ${EAPI} in
	8) ;;
	*) die "${ECLASS}: EAPI ${EAPI:-0} not supported" ;;
esac

if [[ -z ${_AURORA_ECLASS} ]]; then
_AURORA_ECLASS=1

# @ECLASS_VARIABLE: AURORA_PIN
# @PRE_INHERIT
# @DEFAULT_UNSET
# @DESCRIPTION:
# The sources.json key this ebuild builds.

# @ECLASS_VARIABLE: AURORA_REPO
# @PRE_INHERIT
# @DEFAULT_UNSET
# @DESCRIPTION:
# The aurora-silicon GitHub repository that holds AURORA_COMMIT.

# @ECLASS_VARIABLE: AURORA_COMMIT
# @PRE_INHERIT
# @DEFAULT_UNSET
# @DESCRIPTION:
# The full commit of AURORA_REPO that AURORA_PIN records.

# @ECLASS_VARIABLE: AURORA_PACKAGING_COMMIT
# @PRE_INHERIT
# @DEFAULT_UNSET
# @DESCRIPTION:
# The debian-aurora commit the shared packaging files come from.

# @ECLASS_VARIABLE: AURORA_PACKAGING
# @OUTPUT_VARIABLE
# @DESCRIPTION:
# The unpacked debian-aurora tree, when AURORA_PACKAGING_COMMIT is set.

# @FUNCTION: aurora_github_uri
# @USAGE: <repository> <commit>
# @DESCRIPTION:
# Print the SRC_URI entry of a GitHub archive of a commit. The archive's
# top-level directory is <repository>-<commit>.
aurora_github_uri() {
	[[ $# -eq 2 ]] || die "${FUNCNAME}: <repository> <commit> required"
	[[ ${2} =~ ^[0-9a-f]{40}$ ]] || die "${FUNCNAME}: ${2} is not a full commit"
	echo "https://codeload.github.com/aurora-silicon/${1}/tar.gz/${2} -> ${1}-${2}.tar.gz"
}

if [[ -n ${AURORA_COMMIT} ]]; then
	[[ -n ${AURORA_PIN} && -n ${AURORA_REPO} ]] ||
		die "${ECLASS}: AURORA_COMMIT needs AURORA_PIN and AURORA_REPO"
	HOMEPAGE="https://github.com/aurora-silicon/${AURORA_REPO}"
	SRC_URI="$(aurora_github_uri "${AURORA_REPO}" "${AURORA_COMMIT}")"
	S="${WORKDIR}/${AURORA_REPO}-${AURORA_COMMIT}"
fi

if [[ -n ${AURORA_PACKAGING_COMMIT} ]]; then
	SRC_URI+=" $(aurora_github_uri debian-aurora "${AURORA_PACKAGING_COMMIT}")"
	AURORA_PACKAGING="${WORKDIR}/debian-aurora-${AURORA_PACKAGING_COMMIT}"
fi

# @ECLASS_VARIABLE: AURORA_RUST
# @PRE_INHERIT
# @DEFAULT_UNSET
# @DESCRIPTION:
# The Rust release a build pins (alarm-aurora and debian-aurora install it
# with rustup). Its official component archives are fetched like any other
# source and installed into the work directory by aurora_rust_setup, so the
# build uses exactly that compiler without network access.

# @ECLASS_VARIABLE: AURORA_RUST_COMPONENTS
# @PRE_INHERIT
# @DEFAULT_UNSET
# @DESCRIPTION:
# The components of AURORA_RUST to install: rustc, cargo, rust-std, rustfmt,
# rust-src, or rust-std:<target> for the standard library of another
# target (rust-std:aarch64-unknown-none-softfloat for bare-metal code).

# @ECLASS_VARIABLE: AURORA_RUST_HOME
# @OUTPUT_VARIABLE
# @DESCRIPTION:
# Where aurora_rust_setup installs the toolchain.

# @FUNCTION: _aurora_rust_archives
# @INTERNAL
# @DESCRIPTION:
# Print the base name of each AURORA_RUST_COMPONENTS archive.
_aurora_rust_archives() {
	local component target
	for component in "${AURORA_RUST_COMPONENTS[@]}"; do
		if [[ ${component} == rust-src ]]; then
			echo "rust-src-${AURORA_RUST}"
			continue
		fi
		target=aarch64-unknown-linux-gnu
		if [[ ${component} == *:* ]]; then
			target=${component#*:}
			component=${component%%:*}
		fi
		echo "${component}-${AURORA_RUST}-${target}"
	done
}

if [[ -n ${AURORA_RUST} ]]; then
	[[ ${#AURORA_RUST_COMPONENTS[@]} -gt 0 ]] ||
		die "${ECLASS}: AURORA_RUST needs AURORA_RUST_COMPONENTS"
	AURORA_RUST_HOME="${WORKDIR}/aurora-rust-${AURORA_RUST}"
	for _aurora_archive in $(_aurora_rust_archives); do
		SRC_URI+=" https://static.rust-lang.org/dist/${_aurora_archive}.tar.xz"
	done
	unset _aurora_archive
	# Upstream Rust's own binaries, which Portage must not strip or check
	# for Gentoo's flags.
	QA_PREBUILT+=" *"
fi

# @FUNCTION: aurora_rust_setup
# @DESCRIPTION:
# Install the unpacked AURORA_RUST components into AURORA_RUST_HOME and put
# it first in PATH. Call from src_configure (or later) of the build that
# uses it, after src_unpack.
aurora_rust_setup() {
	[[ -n ${AURORA_RUST} ]] || die "${FUNCNAME}: AURORA_RUST is not set"
	local archive
	if [[ ! -x ${AURORA_RUST_HOME}/bin/rustc ]]; then
		for archive in $(_aurora_rust_archives); do
			"${WORKDIR}/${archive}/install.sh" --prefix="${AURORA_RUST_HOME}" \
				--disable-ldconfig >/dev/null ||
				die "Installing ${archive} failed"
		done
	fi
	export PATH="${AURORA_RUST_HOME}/bin:${PATH}"
	export RUSTC="${AURORA_RUST_HOME}/bin/rustc"
	[[ -x ${AURORA_RUST_HOME}/bin/cargo ]] && export CARGO="${AURORA_RUST_HOME}/bin/cargo"
	local version
	version=$("${RUSTC}" --version) || die
	[[ ${version} == "rustc ${AURORA_RUST} "* ]] ||
		die "Pinned Rust ${AURORA_RUST} expected, got ${version}"
	einfo "Using ${version} from ${AURORA_RUST_HOME}"
}

# @FUNCTION: aurora_preset
# @USAGE: <preset file>...
# @DESCRIPTION:
# Install systemd presets into /usr/lib/systemd/system-preset.
aurora_preset() {
	(
		insopts -m 0644
		insinto /usr/lib/systemd/system-preset
		doins "${@}"
	)
}

# @FUNCTION: aurora_user_preset
# @USAGE: <preset file>...
# @DESCRIPTION:
# Install systemd user presets into /usr/lib/systemd/user-preset.
aurora_user_preset() {
	(
		insopts -m 0644
		insinto /usr/lib/systemd/user-preset
		doins "${@}"
	)
}

# @FUNCTION: aurora_apply_presets
# @USAGE: <unit>...
# @DESCRIPTION:
# Apply the system presets to the named units on the merged root, as
# alarm-aurora's install scripts do for each package's units: a fresh install
# gets the state its preset records, an upgrade keeps the owner's choice.
# Call from pkg_postinst.
aurora_apply_presets() {
	[[ -z ${REPLACING_VERSIONS} ]] || return 0
	local unit
	for unit in "${@}"; do
		systemctl --root="${EROOT:-/}" preset "${unit}" ||
			ewarn "Could not apply the preset of ${unit}"
	done
}

# @FUNCTION: aurora_apply_user_presets
# @USAGE: <unit>...
# @DESCRIPTION:
# As aurora_apply_presets, for user units (systemctl --global).
aurora_apply_user_presets() {
	[[ -z ${REPLACING_VERSIONS} ]] || return 0
	local unit
	for unit in "${@}"; do
		systemctl --root="${EROOT:-/}" --global preset "${unit}" ||
			ewarn "Could not apply the user preset of ${unit}"
	done
}

fi
