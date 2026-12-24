# Distribution packaging

This directory contains the package-manager inputs for the releases produced by
`.github/workflows/release.yml`. Release binaries are currently unsigned.

## Linux install script

The user-facing script is [install.sh](../install.sh):

```bash
curl -fsSL https://raw.githubusercontent.com/movloat/sherpa/main/install.sh | sh
```

It downloads `sherpa-linux-x86_64` from the latest GitHub release (or `--version <version>`), verifies
`SHA256SUMS` when the release publishes one, and installs `sherpa` into `$HOME/.local/bin` (or
`--dir <directory>`). The release workflow now generates `SHA256SUMS` for every new release; the
existing v0.1.4 release predates it, so the installer prints a warning and continues for that
version.

## WinGet

The package identifier is `movloat.sherpa`. The checked-in manifests live under
`packaging/winget/manifests/m/movloat/sherpa/` (`0.1.4`, `1.1.0`, `1.2.0`, `1.3.0` and the current
release `1.3.1`).

The initial submission is pending moderation at
<https://github.com/microsoft/winget-pkgs/pull/509752>. The `winget` job in the Release workflow is
skipped while the repository variable `WINGET_ENABLED` is unset; neither that variable nor the
`WINGET_TOKEN` secret is configured yet, so v1.3.1 and later tags publish without touching WinGet.
The current release manifests, including the `Rojo.Rokit >= 1.2.0` dependency, are checked in under
`packaging/winget/manifests/m/movloat/sherpa/1.3.1/`. The pending pull request branch carries the
same 1.3.1 manifests.

The first version must be submitted manually once, because `winget-releaser` updates an existing
package and does not create the first entry:

1. Fork <https://github.com/microsoft/winget-pkgs> under `movloat` (the action assumes the default
   fork owner).
2. Copy the three manifest files into `manifests/m/movloat/sherpa/<version>/` in that fork (the
   pending initial submission uses `1.3.1`).
3. Validate the folder with `winget validate <folder>` on Windows if available, and open a pull
   request to `microsoft/winget-pkgs`.
4. After the package is accepted, create a GitHub Actions secret `WINGET_TOKEN` with a **classic**
   PAT that has `public_repo` and `workflow` scopes, and set the repository variable
   `WINGET_ENABLED=true`. Future releases then update `movloat.sherpa` automatically.

The `winget` job in the Release workflow then publishes future tags through
`vedantmgoyal9/winget-releaser`. It uses `installers-regex: \.exe$` and keeps the five most recent
versions. The package manifest uses `InstallerType: portable`, installs the `sherpa` command and
declares `Rojo.Rokit >= 1.2.0` under `Dependencies.PackageDependencies` so WinGet installs Rokit when
it is missing.

## Homebrew tap

The tap lives at <https://github.com/movloat/homebrew-tap> with a `Formula/sherpa.rb` file.
The formula supports macOS arm64 and Linux x86_64 and depends on `movloat/tap/rokit`
([Formula/rokit.rb](homebrew/Formula/rokit.rb), pinned to Rokit `1.2.0`).

The checked-in [Formula/sherpa.rb](homebrew/Formula/sherpa.rb) is the rendered formula for the
latest release. The Release workflow updates the tap for every new `v*` tag while
`HOMEBREW_TAP_ENABLED=true`. To recreate the tap from scratch:

1. Create the public repository `movloat/homebrew-tap`.
2. Copy `packaging/homebrew/Formula/sherpa.rb` to `Formula/sherpa.rb` in the tap and push it.
3. Create a GitHub Actions secret `HOMEBREW_TAP_TOKEN` with `Contents: Read and write` access to the
   tap repository, and a repository variable `HOMEBREW_TAP_ENABLED=true`.

After that, the `homebrew` job in the Release workflow downloads the Linux and macOS archives,
computes both SHA-256 hashes, renders [sherpa.rb.in](homebrew/sherpa.rb.in) with
[render.sh](homebrew/render.sh), copies [Formula/rokit.rb](homebrew/Formula/rokit.rb), and pushes
the updated `Formula/sherpa.rb` and `Formula/rokit.rb` to the tap.

Users install it with:

```bash
brew tap movloat/tap
brew install sherpa
```

The formula selects `sherpa-macos-arm64.zip` with `depends_on arch: :arm64` on macOS and
`sherpa-linux-x86_64.zip` with `depends_on arch: :x86_64` on Linux.

## Version alignment

Package manifests and automated updates use the release tag `v<version>`; the Windows build verifies
that the tag and `src/version.luau` match. Package managers should be enabled only after the first
release containing their manifest has been checked.
