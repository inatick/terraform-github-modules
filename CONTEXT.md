# Context

`terraform-github-modules` is a public library of reusable OpenTofu modules (compatible
with Terraform) for the `integrations/github` provider. Consumers pin a
released tag. This repo has no backend and manages no real infrastructure.

## Glossary

- **Module**: one of `organization/`, `repository/` and `repositories/`. A
  child module with no provider or backend blocks.
- **Consumer**: a root configuration elsewhere (for example the repo that
  manages the `inatick` org) that calls these modules and runs plan and apply.
- **Example**: `examples/`, a root configuration with placeholder values that
  wires all modules together. CI plans it against a mocked provider.
- **Mocked test**: a `tests/*.tftest.hcl` file using `mock_provider "github"`.
  It needs no credentials.
- **Release**: a `vX.Y.Z` tag plus a GitHub Release, created by semantic-release
  from squash-merged conventional PR titles. There is one version for the whole
  repo.
- **Ruleset**: a set of rules (no deletion, no force push, pull request
  required, required status checks, ...) on matching branches or tags. A
  repository ruleset belongs to one repository; an organization ruleset targets
  many repositories by name or ID and needs GitHub Team. Rulesets replace
  classic branch protection (ADR 0006).
- **Profile**: a named set of repository settings and rulesets in the
  `repositories` module, applied to every repository that lists it (ADR 0007).
- **Default profile**: a profile in `default_profiles`, applied to every
  repository before its own profiles.
- **Resolved configuration**: a repository's effective settings and rulesets
  after merging its profiles and overrides. The `resolved` output of
  `repositories`.
- **Organization membership**: who is in the organization, as an owner or a
  member (`github_membership`). `organization/` manages it only with
  `manage_members`, from `known_members` and the teams. Distinct from team
  membership.
- **Team access**: a permission a repository grants to a team
  (`github_team_repository`). Distinct from team membership, which
  `organization/` manages.
- **Direct collaborator**: a user granted a permission on one repository
  (`github_repository_collaborator`), not through a team. GitHub calls this
  direct access.
- **Unmanaged access**: access that GitHub grants but no module input declares,
  such as a team member or collaborator added by hand. `detect_unmanaged_access`
  reports it as a plan warning and never removes it.
- **App installation**: a GitHub App installed in the organization. These
  modules only choose which repositories it can access
  (`github_app_installation_repository`), when it's set to selected
  repositories. Installing the App, and its permissions, are done on GitHub.
- **Deploy key**: an SSH public key that gives access to one repository
  (`github_repository_deploy_key`), read-only unless set otherwise. GitHub
  doesn't allow the same key on two repositories, so profiles can't set them.
- **Environment**: a named deployment target of one repository
  (`github_repository_environment`), with rules on who approves deployments and
  which branches and tags can deploy. Its secrets and variables aren't managed
  here.
- **Milestone**: a titled goal in one repository, with an optional due date,
  that issues and pull requests are assigned to
  (`github_repository_milestone`). Not part of GitHub Projects, which these
  modules don't manage.
- **Bypass actor**: an App, team, role or deploy key allowed to bypass a
  ruleset, always or only through pull requests.
- **`ci-ok`**: the aggregate CI check, and the only check branch rules require.

## Where to look

- Design: `docs/architecture.md`
- Decisions: `docs/adr/`
- How to contribute, test and release: `CONTRIBUTING.md`
