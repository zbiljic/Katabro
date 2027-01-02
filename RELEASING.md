# Releasing Katabro

Set the version and build number in `Resources/Info.plist`, then run
`mise run check:ci`. Commit and push the release changes to main, then run the
manual [UI Tests workflow](.github/workflows/ui-tests.yml) for that commit.
Confirm that both **CI** and **UI Tests** pass, rehearse that commit, then tag
it. The UI suite has a 60-minute limit and runs separately from routine CI.

CI builds the release ZIP. It includes the app and its bundled `katabro` CLI for
Apple silicon Macs running macOS 14 or later; Intel Macs are not supported.
`mise run package` creates an ad hoc signed `dist/Katabro-VERSION-arm64.zip` and
its SHA-256 checksum for [local checks](#local-checks) only. Never upload it to
a release. `mise run package:clean` removes `dist`.

## Signing and rehearsal

Before tagging, run the [Release workflow](.github/workflows/release.yml)
manually on main. It submits to Apple and checks the stapled ZIP on a fresh
Mac. Manual runs never create a tag or a GitHub release. Rerunning an old run
repeats its original commit, so start a new run to rehearse a newer one.
Actions artifacts are downloadable by repository readers, including on public
repositories.

Test the candidate ZIP and helper on a clean Mac. Also install it over an ad
hoc build on a Mac that has run one: the signature changes, so check that the
app opens, browser profiles, folder sync, shortcuts and screen URL capture still
work, and macOS shows no unexpected data access prompt. Mention anything that
users must allow again in the release notes.

## Tagging

Tag the rehearsed commit with the app version (for example, `0.4.0`). Main may
have moved on since, so name the commit:

```sh
git tag v0.4.0 REHEARSED_COMMIT
git push origin v0.4.0
```

The tag run rebuilds, signs and verifies its own bytes before creating a draft.
Approve signing within 7 days, before the unsigned package expires. Test the
actual draft, then click **Publish release** on GitHub.

After publishing, update `version` and `sha256` in
`Casks/katabro.rb` in [the Homebrew tap](https://github.com/zbiljic/homebrew-tap)
using the checksum attached to that release, then commit and push the cask.
With the first notarized release, also remove the ad hoc signing caveat there.

## One-time configuration

- Protect main and version tags, restrict tag creation to trusted maintainers
  and configure the macos-release environment for main and v* tags only.
  Review the exact commit and signing scripts before approving deployments.
- Set **repository variable** APPLE_TEAM_ID so the independent verifier can
  read it too. Put the following five secrets only in **macos-release**.
- MACOS_SIGNING_P12 is the base64-encoded, encrypted Developer ID Application
  identity including its private key. MACOS_SIGNING_P12_PASSWORD unlocks it.
- ASC_KEY_ID and ASC_ISSUER_ID identify the App Store Connect team key.
  ASC_PRIVATE_KEY_P8 contains the original multiline PEM. Restrict the key's
  role and consider team-wide access before provisioning.
- Use a hosted runner. The CI script replaces the disposable user keychain
  search list. Never run scripts/sign-ci on your personal Mac.

## Local checks

`mise run package:test` tests the release scripts offline. After
`mise run package`, `mise run package:inspect` checks the ad hoc package.
Release-related pull requests run all three without Apple secrets.

A real local submission needs a valid signing identity in your keychain and
these environment variables:

- APPLE_TEAM_ID for both signing and verifying.
- To notarize, either NOTARY_PROFILE, the name of a saved notarytool profile,
  or ASC_KEY_ID, ASC_ISSUER_ID and ASC_PRIVATE_KEY_P8 for an App Store Connect
  team key. ASC_PRIVATE_KEY_P8 holds the key itself, not a path to it.
  NOTARY_PROFILE wins if both are set.

```sh
export APPLE_TEAM_ID=YOURTEAMID NOTARY_PROFILE=mac-releases
mise run package:sign
```

This signs the package into `dist/signed` and verifies it. Signing first
removes any earlier signed ZIP of the same version. Only use dist/signed after
the task succeeds. If Apple times out, check notarytool history and the
submission log before resubmitting. A failed run must never be replaced with an
ad hoc ZIP.

## Release notes

The release description can be edited before or after publishing, on GitHub
or with the local task below. CI does not generate a change summary.

Write the complete release description in `dist/release-notes-v0.2.0.md`,
then update the existing release:

```sh
mise run release-notes v0.2.0 dist/release-notes-v0.2.0.md
```

This requires an authenticated `gh` CLI and replaces the full description,
so keep the installation and signing information in the file. It leaves
assets and the draft/published status unchanged.
