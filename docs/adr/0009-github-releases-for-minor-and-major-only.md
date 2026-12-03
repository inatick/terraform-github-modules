# 0009. GitHub Releases only for minor and major versions

- Status: Accepted
- Date: 2026-12-03
- Supersedes: the `github` plugin part of [0004](0004-semantic-release-single-version.md)

## Context

[0004](0004-semantic-release-single-version.md) uses the stock
`@semantic-release/github` plugin, which creates a GitHub Release for every
version. Patch releases add noise to the Releases page and to anyone watching
releases. The `@semantic-release/github` plugin has no option to skip them.

## Decision

- `.releaserc.json` uses a local wrapper, `release/github-no-patch.mjs`, in
  place of `@semantic-release/github`. It calls the real plugin except for
  patch versions.
- **Patch versions (`X.Y.Z` with `Z > 0`) get a tag but no GitHub Release.**
  The `publish` and `success` steps are skipped for them. The decision is made
  by version, not commit type, so a pre-release of a minor (for example
  `1.1.0-beta.2`) still gets a Release.
- **Minor and major Release notes start at the previous `X.Y.0` tag**, not the
  previous tag, so fixes shipped in skipped patches appear in the next Release.
  The compare link spans the same range.
- **Channel promotion:** if semantic-release promotes a patch to another
  channel (for example `next` to `main`), the wrapper updates the `X.Y.0`
  Release instead, so no Release is created for the patch.
- `git-log-parser` and `semver`, which the wrapper imports, are pinned in
  `package.json`.
- **Forcing a Release for a patch**, for when one is really needed:
  - At release time: put `[release]` (any case) in the PR title, or anywhere
    in a commit message in the release. The wrapper then publishes the patch
    and removes the marker from all release notes.
  - After the patch was tagged: the manually run `force-github-release.yml`
    workflow runs `release/force-github-release.mjs <tag>`. It only accepts an
    existing stable patch tag, never creates tags, and only sets "Latest" if
    the tag is the newest version. It has a dry-run option that prints the
    notes.
  - Both use notes since the previous `X.Y.0` tag, like minor Releases.
- The force workflow uses the release GitHub App token, with `contents: write`
  only. This adds a third workflow to the App token users in
  [0005](0005-supply-chain-hardening.md). It follows the same hardening as
  `release.yml`: no dependency cache, `npm audit signatures`, and it only runs
  from `main`.

## Consequences

- Every version is still tagged `vX.Y.Z`, and consumers still reference
  `//<module>?ref=vX.Y.Z`. Only the GitHub Release is skipped.
- A fix is not announced until the next minor or major Release, unless it is
  forced. Its tag is available immediately.
- Notes for a forced patch are cumulative: a second forced patch in the same
  minor repeats the fixes of the first.
- Anyone with write access can run the force workflow (from `main` only). It
  can only add a Release for a tag that already exists.
- Issues and pull requests fixed in a patch get no "released in" comment.
- The wrapper reads tags and commits itself, so the release job needs full
  history (`fetch-depth: 0`, already set in `release.yml`).
- semantic-release pushes the tag before the `publish` step. If `publish` fails
  for a minor or major version, re-running does not retry it. Create the
  Release from the existing tag, or ask a maintainer to remove the tag and
  re-run.
- The wrapper depends on the `@semantic-release/github` and
  `@semantic-release/release-notes-generator` plugin interfaces. Check it when
  Dependabot bumps either plugin.
