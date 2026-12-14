# Contributing

## Toolchain

| Tool | Version source |
|------|----------------|
| OpenTofu | `.opentofu-version` |
| Terraform (compatibility checks only) | `.terraform-version` |
| TFLint | `TFLINT_VERSION` in `.github/workflows/ci.yml`. The plugin version is in `.tflint.hcl` |
| terraform-docs | `TERRAFORM_DOCS_VERSION` in `.github/workflows/ci.yml` |
| pre-commit | `.pre-commit-config.yaml` |
| Node.js (release tooling only) | `.nvmrc` |

When you bump a version, change it in the file listed above, so that CI and
local runs stay in step.

```bash
pre-commit install   # pre-commit and commit-msg hooks
make help            # list targets
make ci              # pre-commit + validate + test, the same as CI's OpenTofu leg
```

## Rules for module code

- **Keep the code compatible with Terraform.** Don't use `.tofu` files or any
  OpenTofu-only syntax or features in modules. CI runs validate and test with
  both tools. See [ADR 0001](docs/adr/0001-opentofu-primary-terraform-compatible.md).
- **No `provider` or `backend` blocks** in `organization/`, `repository/` or
  `repositories/`. Consumers configure the provider.
- **Shared types.** The ruleset, label, milestone and environment types are copied in
  `repository/` and `repositories/`, the `rules` object also in `organization/`, and
  `repositories/`' settings type mirrors `repository/`'s inputs. Change every
  copy together. `scripts/check-type-drift.py` (a pre-commit hook) fails if
  they differ. A new `repository` input must also be added to the settings
  type and the module call in `repositories/`.
- Every module has `main.tf`, `variables.tf`, `outputs.tf` and `versions.tf`.
  TFLint enforces this.
- Every variable and output needs a `type` (variables) and a `description`.
- Don't commit `.terraform.lock.hcl` for child modules. Only `examples/` keeps a
  lock file. It is an OpenTofu lock file: change it only with `tofu init` (for
  example `tofu init -upgrade` in `examples/`). `terraform init` rewrites it
  for `registry.terraform.io`, which fails CI, so `make validate` and
  `make test` with `TOOL=terraform` put it back when they finish.
- terraform-docs generates the section of each README between
  `<!-- BEGIN_TF_DOCS -->` and `<!-- END_TF_DOCS -->`. Run `make docs`, and
  don't edit that section by hand.

## Tests

Each module has native tests in `<module>/tests/*.tftest.hcl`. They use
`mock_provider "github" {}`, so they need no token and no network access to
GitHub.

```bash
make test                 # OpenTofu
make test TOOL=terraform  # Terraform
cd repository && tofu init -backend=false && tofu test   # a single module
```

When you change behaviour, add or update a `run` block that asserts it. Use
`command = plan` unless you need computed values, and `expect_failures` for
variable validation. Keep test syntax to what both `tofu test` and
`terraform test` support.

## Commits, PR titles and releases

PRs are **squash-merged**, so the **PR title** becomes the commit on `main`.
It must follow [Conventional Commits](https://www.conventionalcommits.org/),
and the `PR title` check enforces this. The title decides the release:

| Title | Release |
|-------|---------|
| `fix: ...` | patch (`v1.2.3` → `v1.2.4`), tag only, no GitHub Release |
| `fix: ... [release]` | patch, with a GitHub Release (see below) |
| `feat: ...` | minor (`v1.2.3` → `v1.3.0`) |
| `feat!: ...`, or a `BREAKING CHANGE:` footer | major (`v1.2.3` → `v2.0.0`) |
| `chore:`, `docs:`, `ci:`, `test:`, `refactor:` ... | no release |

Treat a change as breaking if it removes or renames an input or output, changes
an input's type in an incompatible way, changes a default that alters
infrastructure, or raises `required_version` or the provider constraint.

Releases are fully automated. Once CI passes on `main`, semantic-release tags
the next version. Minor and major versions also get a GitHub Release, whose
notes cover everything since the previous minor, including fixes from
patch-only tags (ADR 0009). Never create tags by hand. To
preview the next version, run `make release-dry-run` (needs Node from
`.nvmrc`, `npm ci` and `gh auth login`).

If a patch really needs a GitHub Release (for example, a security fix that
users must hear about), add `[release]` to the PR title before merging. The
marker is removed from the release notes. If the patch is already tagged, run
the **Force GitHub Release** workflow from `main` instead. It only works on an
existing patch tag:

```shell
gh workflow run force-github-release.yml -f tag=v1.4.3 -f dry_run=true  # preview the notes
gh workflow run force-github-release.yml -f tag=v1.4.3
```
