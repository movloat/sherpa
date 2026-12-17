# Code signing policy

**Status:** SignPath Foundation signing is deferred. No signed release has been published yet;
Windows executables in current releases are unsigned. The repository contains the prepared policy,
artifact configuration and guarded workflow, but signing is not a current release requirement and
will be revisited later.

## What will be signed

The Windows x86_64 release executable `sherpa-windows-x86_64.exe`, built from the tagged source in
this repository by the Release workflow on GitHub-hosted runners. The `sherpa-windows-x86_64.zip`
asset is rebuilt from that signed executable. The Linux executable is not covered by Authenticode
and stays unsigned.

Only binaries built from this repository's source code are submitted. Third-party tools that sherpa
invokes at runtime are not signed by this project.

## Signing process

1. A `v*` tag starts the public Release workflow on GitHub-hosted runners.
2. The workflow builds the executable, stamps its PE metadata with the sherpa name and release
   version (using a SHA-256-pinned rcedit build), and uploads the unsigned executable as a GitHub
   Actions artifact.
3. It submits a SignPath signing request for that artifact. Every release is approved manually by
   the project approver before SignPath signs it.
4. SignPath signs the executable with a certificate issued to SignPath Foundation. The private key
   is held by SignPath in an HSM and is never stored in this repository.
5. The workflow verifies the Authenticode signature, rebuilds the zip archive from the signed
   executable and publishes the release.

Signing is inactive until the repository variable `SIGNPATH_ENABLED` is set to `true` and the
SignPath organization, project, signing policy, artifact configuration and API token exist.

## Team roles

This is currently a single-maintainer project. The same person holds every role; this is stated
explicitly rather than implying a larger team.

* **Authors** (commit access; may modify the repository):
  [@movloat](https://github.com/movloat)
* **Reviewers** (review changes from people without commit access):
  [@movloat](https://github.com/movloat). Every external pull request is reviewed before merge.
* **Approvers** (approve each signing request):
  [@movloat](https://github.com/movloat). Each signing request requires explicit manual approval.

Anyone with commit or signing responsibilities must use multi-factor authentication for both
GitHub and SignPath.

## Distribution

Releases are published at <https://github.com/movloat/sherpa/releases>. The installation
instructions are in the [README](../README.md#installation).

## Privacy policy

Sherpa is a local CLI. It does not collect telemetry, analytics or usage data, and it does not send
project sources or configuration to any server.

For Roblox projects, `sherpa sync` may download `globalTypes.d.luau` from
`https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau` to
cache Luau/LSP typedefs in `.sherpa/`. That is the only automatic network request made by sherpa;
it transfers no project content. Network activity performed by third-party tools invoked by sherpa
(Rokit, pesde, Rojo, Lune, Lute, rocale-cli and others) is governed by their own policies.

Except for that automatic typedef request and network activity of third-party tools the user
invokes, this program will not transfer any information to other networked systems unless
specifically requested by the user or the person installing or operating it.

## SignPath attribution

Once signing is active: "Free code signing provided by
[SignPath.io](https://about.signpath.io/), certificate by
[SignPath Foundation](https://signpath.org/)."
