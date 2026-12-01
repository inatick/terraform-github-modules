# 0008. Repository file contents are out of scope

- Status: Accepted
- Date: 2026-12-01

## Context

Rulesets can require review from code owners (`require_code_owner_review`),
which has no effect without a CODEOWNERS file in the repository. That raises
the question of whether the `repository` module should manage CODEOWNERS, and
by extension other common files (workflows, Dependabot configuration, issue
templates), with `github_repository_file`.

## Decision

The modules manage repository settings, rulesets and access. They don't manage
the contents of files in repositories, including CODEOWNERS. Files stay in the
repository they apply to.

The reasons:

- **It conflicts with rulesets.** `github_repository_file` commits to a branch
  directly. A ruleset that requires pull requests on that branch rejects the
  commit unless the identity running apply is a bypass actor, and then changes
  to review rules skip review.
- **It needs broader credentials.** Apply would need write access to the
  contents of every repository, on top of administration.
- **It splits ownership.** CODEOWNERS paths follow the code layout. Moving a
  directory would need a change in a second repository, and edits made in the
  repository itself would be reverted by the next apply.

The modules do manage what code owner review depends on outside the file: the
rule itself, and team access, because GitHub ignores code owners that don't
have write access to the repository.

`gitignore_template` and `license_template` aren't exceptions. They are options
of repository creation, and the modules don't manage the resulting files
afterwards.

Alternatives considered:

- **A `codeowners` input on `repository`.** Rejected for the reasons above.
- **Committing to a branch and opening a pull request** with
  `github_repository_file` and `github_repository_pull_request`. Apply would
  finish before the change takes effect, and the state would track a branch
  that is deleted on merge.
- **Template repositories.** They only set the files of new repositories, so
  consumers can use them, but they don't keep existing ones in step.

## Consequences

- Consumers add `.github/CODEOWNERS` to each repository, and should list that
  file in it so that ownership changes need review too.
- Consumers that need the same file in many repositories use a sync workflow
  that opens pull requests. Those that accept the trade-offs can use
  `github_repository_file` in their own root configuration.
- Nothing here checks that a repository with `require_code_owner_review` has a
  CODEOWNERS file. Without one, the rule requires no extra review.
- Requests to manage file contents are closed with a link to this record.
