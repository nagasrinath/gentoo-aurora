# Aurora Silicon assistant policy: gentoo-aurora

**Org rulebook:** https://github.com/aurora-silicon/agent-guidelines/blob/main/AGENTS.md (binding; this file only adds repo specifics).

This is Aurora Silicon's own policy for AI coding assistants working in
this repository. It is the only assistant instruction file this tree
carries. Upstream projects' instruction files are never carried here.

AGENTS.md, CLAUDE.md and GEMINI.md are copies of .github/aurora/AGENTS.md.
To change the policy, edit .github/aurora/AGENTS.md.

## Repo specifics

- Commits carry the human author and a human `Signed-off-by` (DCO) only. No AI attribution anywhere (`Assisted-by`, `Co-Authored-By` naming a tool, agent `Signed-off-by`, "Generated with" lines, model or tool names, or session links) in commits, PR titles and bodies, comments or reviews.
- The repository is a Portage repository. Ebuilds follow [docs/packaging.md](docs/packaging.md): EAPI 8, `inherit aurora` with `AURORA_PIN`, `AURORA_REPO` and `AURORA_COMMIT` for a pinned Aurora source, `AURORA_PACKAGING_COMMIT` for debian-aurora's shared packaging files, `AURORA_RUST` for the pinned Rust toolchain, and every crate in `CRATES` (`scripts/cargo-crates.py`). Builds fetch nothing at build time.
- A pin changes in `sources.json` and every ebuild that builds it, in one commit, with a revision or version bump; `scripts/check-overlay.py` fails otherwise.
- Hardware safety values come from the machine, never from tables or constants in an ebuild. Speaker output stays off unless a protection daemon holds it; no package may enable speakers another way. speakerguardd v2 is the only speaker protection; no install gets an Asahi speaker graph or speakersafetyd.
- No Apple code, firmware or tuning values, and no private keys, in this repository. The development signing key (`scripts/dev-signing-key`) stays local; `scripts/sign-binhost --production` refuses a repository that carries it.
- `scripts/build-image` follows alarm-aurora's and debian-aurora's image builds; [docs/images.md](docs/images.md) lists where Gentoo differs. A change to their build has a counterpart here, or a note in that document.
- `scripts/check-basics.py` keeps debian-aurora's checks and command line. A new basic every image must have goes there, with a passing and a failing case in `tests/`.
- `.github/workflows/images.yml` uploads `<profile>-candidate` with `out/<profile>-filesystems.tar.zst{,.sha256}` and attests the archive; aurora-distributions' `build-payload.yml` reads exactly that.
- Pin third-party actions by full commit SHA.

## Before a pull request

```sh
python3 -m unittest discover -s tests
python3 scripts/check-overlay.py
for file in scripts/*; do [[ -f $file ]] && head -n 1 "$file" | grep -q bash && bash -n "$file"; done
pkgcheck scan --keywords=-ProfileError,-UnknownCategoryDirs,-NonsolvableDepsInDev,-NonsolvableDepsInStable \
  --profiles aurora/minimal,aurora/kde,aurora/gnome
scripts/check-resolution        # on a Gentoo system with this repository as "aurora"
```
