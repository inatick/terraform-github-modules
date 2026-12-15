# terraform-github-modules

[![CI](https://github.com/inatick/terraform-github-modules/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/inatick/terraform-github-modules/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/inatick/terraform-github-modules?sort=semver)](https://github.com/inatick/terraform-github-modules/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Reusable OpenTofu modules for managing GitHub organizations, teams, repositories
and rulesets. Built and tested with OpenTofu, and kept compatible with
Terraform.

This repository contains **modules only**. It has no backend and manages no
real state. Use the modules from your own root configuration.

## Modules

| Module | Manages |
|--------|---------|
| [`organization`](organization/README.md) | Organization settings, teams and memberships, organization rulesets |
| [`repository`](repository/README.md) | One repository, its Actions and security settings, rulesets, labels, milestones, environments, team access and GitHub App installations (private and squash-only by default) |
| [`repositories`](repositories/README.md) | Many repositories from shared **profiles**: define settings, rulesets, team access, App installations, labels, milestones and environments once, apply them everywhere, override per repository |

[`examples/`](examples/README.md) shows `repositories` with profiles and the
`organization` module, and CI plans it against a mocked provider.

## Usage

Reference a module by its subdirectory and pin a released tag:

```hcl
module "repos" {
  source = "git::https://github.com/inatick/terraform-github-modules.git//repositories?ref=v2.0.0"

  owner            = "my-org"
  default_profiles = ["protected"]

  profiles = {
    protected = {
      settings = { delete_branch_on_merge = true }
      rulesets = {
        protect-default-branch = {
          rules = { pull_request = { required_approving_review_count = 1 } }
        }
      }
    }
  }

  repositories = {
    api-service = { description = "The main API service", settings = { is_private = false } }
    web-app     = { description = "The web front end", settings = { is_private = false } }
  }
}
```

For a single repository, use the [`repository`](repository/README.md) module
and its `rulesets` input directly.

Configure the `integrations/github` provider in your root configuration, for
example with `GITHUB_TOKEN` and `GITHUB_OWNER` in the environment. The modules
don't contain provider blocks.

## GitHub plan requirements

| Feature | Free | Team and above |
|---------|------|----------------|
| Repository settings, teams, team access, labels, milestones, profiles | yes | yes |
| Secret scanning and push protection | public repositories only | private repositories need a license |
| Environments with branch and tag patterns | public repositories only | all repositories |
| Environment reviewers, wait timer, self-review and admin bypass rules | public repositories only | private repositories need GitHub Enterprise |
| Repository rulesets | public repositories only | all repositories |
| Organization rulesets | no | yes |

The `repositories` module checks the organization's plan and fails at plan time
if a private repository on GitHub Free has rulesets, unless you set
`on_unsupported_rulesets = "skip"`. It also fails if a private repository has
environments or environment rules that the plan doesn't support.

## Compatibility

| Tool | Supported | Tested in CI |
|------|-----------|--------------|
| OpenTofu (primary) | `>= 1.8.0` | version in [`.opentofu-version`](.opentofu-version) |
| Terraform | `>= 1.8.0` | version in [`.terraform-version`](.terraform-version) |
| `integrations/github` provider | `~> 6.13` (`organization`: `~> 6.0`) | |

## Versioning and upgrading

The whole repository has one [semantic version](https://semver.org/). Every
merge to `main` that contains a `fix:` or `feat:` change is released
automatically. Release notes are on the
[Releases](https://github.com/inatick/terraform-github-modules/releases) page.

**Renamed** (2026-11-29): this repository was `inatick/terraform-github`.
The old URL no longer redirects, so `tofu init` fails with "repository not
found" for `source` addresses that use it. Change them to
`git::https://github.com/inatick/terraform-github-modules.git//<module>?ref=<tag>`.
Tags are unchanged, so keep the same `?ref=`.

**Provider `>= 6.13`** (from `v2.3.0`): the `repository` and `repositories`
modules need `integrations/github` `6.13` or later, the first version whose
`github_repository_ruleset` accepts `User` bypass actors. If your lock file
pins an older provider, run `tofu init -upgrade`.

**Provider `>= 6.12`** (from `v2.2.0`): the `repository` and `repositories`
modules need `integrations/github` `6.12` or later, for
`github_repository_vulnerability_alerts`. If your lock file pins an older
provider, run `tofu init -upgrade`.

**Upgrading from `v0.x`** (`v0.0.1`, `v0.1.0`) (breaking changes in `v1.0.0`):

- The repository root is no longer a root configuration. The placeholder
  `main.tf` was removed. Reference the modules by subdirectory as shown above.
- `examples/full_setup.tf` is now `examples/main.tf`.
- The modules now require OpenTofu or Terraform `>= 1.8.0`.
- `branch_protection.repository_id` is now a `string` (repository name or node
  ID), which fixes passing `module.<repo>.repository_id` into it. Numeric values
  still work.

**Upgrading to `v2`** (from `v1.x`):

`v2.0.0` removes:

- the `branch_protection` module (use rulesets)
- the `repository` inputs `has_branch_protection` and
  `branch_protection_config`, which were never used
- the `organization` inputs `organization_rulesets` (use `rulesets`) and
  `projects`, which was never used

`v2.0.0` also adds repository rulesets, organization `rulesets` and the
`repositories` module.

Migrate in this order, so that no branch is ever unprotected and no
repository is recreated. Each module call has its own `?ref=`, so you can keep
`branch_protection` on `v1.0.0` while the other modules move to `v2.0.0`:

1. Bump the `repository` and `organization` module calls to `?ref=v2.0.0`.
   Remove the inputs that no longer exist (`has_branch_protection`,
   `branch_protection_config`, `projects`), and add the ruleset that replaces
   each `branch_protection` call. Leave the `branch_protection` calls on
   `?ref=v1.0.0` for now, and apply. Rulesets and classic protection can exist
   together, so the branch stays protected throughout. For example:

   ```hcl
   module "repo" {
     source = "git::https://github.com/inatick/terraform-github-modules.git//repository?ref=v2.0.0"

     repository_name = "api-service"
     rulesets = {
       # Replaces module "main_protection" (branch_protection, branch = "main").
       protect-default-branch = {
         rules = {
           pull_request = {
             required_approving_review_count = 1
             dismiss_stale_reviews_on_push   = true
           }
           required_status_checks = { checks = [{ context = "ci-ok" }] }
         }
       }
     }
   }
   ```

   `enforce_admins = true` has no direct equivalent. Rulesets apply to
   everyone who isn't a bypass actor, so leave `bypass_actors` empty to get the
   same effect.
2. Remove the `branch_protection` module calls and apply. The plan should
   destroy only the `github_branch_protection` resources, which deletes the
   classic rules.
3. If you used `organization_rulesets`, replace it with `rulesets` (GitHub
   Team or above). The old deletion-only ruleset
   (`github_organization_ruleset.this`) is destroyed and the new ones are
   created. Do this in the same change as step 1 for the `organization` module.
4. Optionally, move per-repository `module "repository"` calls into the
   `repositories` module with `moved` blocks. See
   [repositories/README.md](repositories/README.md#moving-existing-repositories-into-this-module).
   Recreating a repository would archive it, so check that the plan shows
   `has moved to` and no create or destroy.

## Development

```bash
mise install            # or install tofu, tflint, terraform-docs and pre-commit yourself
pre-commit install      # installs the pre-commit and commit-msg hooks
make ci                 # what CI runs: pre-commit, validate and test (OpenTofu)
make test TOOL=terraform
```

Run `make help` to list all targets. See [CONTRIBUTING.md](CONTRIBUTING.md) for
the commit convention and the release process, and
[docs/architecture.md](docs/architecture.md) and [docs/adr/](docs/adr/) for
design decisions.

## Defaults

| Variable | Module | Default | Description |
|----------|--------|---------|-------------|
| `is_private` | repository | `true` | Repository visibility |
| `allow_squash_merge` | repository | `true` | Allowed merge strategy |
| `allow_merge_commit` | repository | `false` | Allowed merge strategy |
| `allow_rebase_merge` | repository | `false` | Allowed merge strategy |
| `archive_on_destroy` | repository | `true` | Archive rather than delete on destroy |
| `merge_commit_title`, `merge_commit_message`, `squash_merge_commit_title`, `squash_merge_commit_message` | repository | GitHub's defaults | Commit title and body for merge and squash merges |
| `topics` | repository | `null` (unmanaged) | Repository topics; when set, replaces them all |
| `vulnerability_alerts` | repository | `null` (unmanaged) | Dependabot alerts on or off |
| `rulesets.*.rules.deletion` | repository | `true` | Block deleting the branch or tag |
| `rulesets.*.rules.non_fast_forward` | repository | `true` | Block force pushes |
| `on_unsupported_rulesets` | repositories | `"fail"` | Fail the plan for rulesets GitHub Free can't apply |
