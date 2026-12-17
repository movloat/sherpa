# SignPath Foundation application pack

This file is the draft for the SignPath Foundation open-source application. It is not an
announcement that sherpa is signed. See [CODE_SIGNING_POLICY.md](CODE_SIGNING_POLICY.md) for the
public policy.

## Current status

- **Application:** prepared, deferred and not submitted.
- **Signing:** inactive. Windows releases remain unsigned; signing is not a current priority.
- **Repository:** <https://github.com/movloat/sherpa>
- **License:** MIT (`LICENSE`; vendored Lute batteries are MIT).
- **Releases:** <https://github.com/movloat/sherpa/releases> (v0.1.0 through v0.1.4 as of 2026-12-17).
- **Build system:** GitHub Actions, public workflow `.github/workflows/release.yml`, GitHub-hosted
  runners only.
- **Target artifact:** Windows x86_64 `sherpa-windows-x86_64.exe`. The Linux executable is not
  covered by SignPath Authenticode signing.

Repository metadata observed on 2026-12-17: 0 stars, 0 forks, 1 contributor, created 2026-12-11,
5 releases. The project is very new. SignPath reviews project reputation as well as technical
fitness and has declined similar early-stage projects that lacked independent reviews or community
discussion; an application now may be declined or deferred. Do not claim signing is active until a
release contains a verified signature.

## Form fields

Use the current wording of the form at <https://signpath.org/apply>; the values below are ready to
copy or adapt.

| Field | Suggested value |
| :--- | :--- |
| Project name | `sherpa` |
| Repository / homepage | `https://github.com/movloat/sherpa` |
| Download URL | `https://github.com/movloat/sherpa/releases` |
| License | MIT |
| Category | Developer Tools |
| Build system | GitHub Actions (`GitHub`) |
| Privacy policy | `https://github.com/movloat/sherpa/blob/main/docs/CODE_SIGNING_POLICY.md#privacy-policy` |
| Code signing policy | `https://github.com/movloat/sherpa/blob/main/docs/CODE_SIGNING_POLICY.md` |
| Maintainer / approver | GitHub `@movloat` |
| Contact e-mail | maintainer's real e-mail (not stored in this repository) |
| MFA | confirm GitHub and SignPath MFA before the interview/onboarding |

### Project description

> Sherpa is a command-line orchestrator for Luau development on Roblox, Lune and Lute. It reads a
> single `sherpa.toml` and generates project configuration, IDE settings, Rojo/darklua projects and
> CI pipelines; it also runs the build, check, test and dev workflows. The project ships a
> self-contained Windows x86_64 executable and a Linux x86_64 executable through GitHub Releases.
> The Windows executable is built from this public repository by GitHub Actions on GitHub-hosted
> runners. Sherpa runs locally; its only automatic network request is an HTTPS download of
> `globalTypes.d.luau` for Roblox projects.

### Reputation notes

Be factual:

- public MIT repository with a public CI and release workflow;
- releases include the Windows executable and its zip archive;
- no external reviews, media coverage or independent adoption have been documented yet;
- the project is maintained by one person.

If SignPath asks for third-party evidence, do not manufacture it. Apply again after users have
published independent reviews, discussions or substantial adoption.

## SignPath setup after approval

The repository is prepared for these SignPath values; create the same slugs in SignPath:

| SignPath setting | Value |
| :--- | :--- |
| Organization ID | repository variable `SIGNPATH_ORGANIZATION_ID` |
| Project slug | `sherpa` (repository variable `SIGNPATH_PROJECT_SLUG`) |
| Signing policy slug | `release-signing` (repository variable `SIGNPATH_SIGNING_POLICY_SLUG`) |
| Artifact configuration slug | `sherpa-windows-exe` (repository variable `SIGNPATH_ARTIFACT_CONFIGURATION_SLUG`) |
| API token | GitHub Actions secret `SIGNPATH_API_TOKEN` |
| Activation switch | repository variable `SIGNPATH_ENABLED=true` |

The artifact configuration is committed at `.signpath/sherpa-windows-exe.xml`. It restricts signing
to one PE file and requires the `ProductName`, `ProductVersion`, `FileVersion`, `CompanyName`,
`LegalCopyright` and `OriginalFilename` metadata that the release workflow stamps on the executable.
The expected artifact configuration name is `sherpa-windows-exe`.

Keep the API token as a submitter secret. Do not put it in repository variables, scripts or logs.
The token must belong to a SignPath user with submitter permission and MFA enabled.

## Submission checklist

- [ ] Confirm GitHub account MFA is enabled.
- [ ] Confirm the contact e-mail and prepare to enable MFA for the SignPath account.
- [ ] Review [CODE_SIGNING_POLICY.md](CODE_SIGNING_POLICY.md); the policy must be public before
      submission.
- [ ] Set `SIGNPATH_ENABLED` only after SignPath approval. Leaving it unset keeps releases on the
      existing unsigned path.
- [ ] Run a test release (or a manual workflow dispatch from a `v*` tag) and confirm
      `Get-AuthenticodeSignature` reports `Valid` for the published Windows executable.
- [ ] Update the status at the top of [CODE_SIGNING_POLICY.md](CODE_SIGNING_POLICY.md) only after a
      signed release is actually published.
