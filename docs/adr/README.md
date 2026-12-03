# Architecture decision records

Each record is named `NNNN-title.md` and has the sections Status, Context,
Decision and Consequences. Don't edit an accepted record to change its
decision: add a new record that supersedes it.

| ADR | Title | Status |
|-----|-------|--------|
| [0001](0001-opentofu-primary-terraform-compatible.md) | OpenTofu first, Terraform compatible | Accepted |
| [0002](0002-module-repo-ci-without-plan-apply.md) | CI for a module repository has no plan or apply | Accepted |
| [0003](0003-mock-provider-unit-tests.md) | Native tests with a mocked provider | Accepted |
| [0004](0004-semantic-release-single-version.md) | semantic-release, one version for the whole repo | Accepted, partly superseded by 0009 |
| [0005](0005-supply-chain-hardening.md) | CI supply-chain hardening | Accepted |
| [0006](0006-rulesets-replace-branch-protection.md) | Rulesets replace classic branch protection | Accepted |
| [0007](0007-profiles-for-repository-config.md) | Profiles for applying shared configuration to many repositories | Accepted |
| [0008](0008-repository-file-contents-out-of-scope.md) | Repository file contents are out of scope | Accepted |
| [0009](0009-github-releases-for-minor-and-major-only.md) | GitHub Releases only for minor and major versions | Accepted |
