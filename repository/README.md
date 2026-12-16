# Repository module

Manages a single GitHub repository (visibility, merge methods, enabled
features, templates and Actions settings), its rulesets, labels, deploy keys,
and team and collaborator access to it. Defaults are opinionated: private,
squash-merge only, archived (not deleted) on destroy.

To apply the same configuration to many repositories, use the
[repositories](../repositories/README.md) module, which calls this one.

## Usage

```hcl
module "repo" {
  source = "git::https://github.com/inatick/terraform-github-modules.git//repository?ref=v2.0.0"

  repository_name = "my-new-repo"
  description     = "A sample repository"
  is_private      = false

  rulesets = {
    protect-default-branch = {
      rules = {
        pull_request = { required_approving_review_count = 1 }
      }
    }
  }
}
```

Passing `null` for any setting uses its default.

## Rulesets

`rulesets` is a map of ruleset name to ruleset. Every attribute is optional:

| Attribute | Default | Notes |
|-----------|---------|-------|
| `target` | `"branch"` | `"branch"` or `"tag"`. Push rulesets aren't supported. |
| `enforcement` | `"active"` | `"active"` or `"disabled"`. `"evaluate"` needs GitHub Enterprise and isn't supported. |
| `include` | `["~DEFAULT_BRANCH"]` for branches, `["~ALL"]` for tags | Ref patterns such as `refs/heads/main` or `refs/tags/v*`. |
| `exclude` | `[]` | |
| `bypass_actors` | `[]` | `actor_type` is `Integration`, `OrganizationAdmin`, `RepositoryRole`, `Team`, `DeployKey` or `User` (a user's numeric ID). `bypass_mode` defaults to `"always"`. Organization rulesets don't accept `User`. |
| `rules` | deletion and force pushes blocked | See below. |

`rules` supports `creation`, `update`, `deletion` (default `true`),
`non_fast_forward` (default `true`, blocks force pushes),
`required_linear_history`, `required_signatures`, `pull_request` and
`required_status_checks`. `pull_request` defaults to one approving review,
stale reviews dismissed on push and conversations resolved before merging.

> [!IMPORTANT]
> On the GitHub Free plan, rulesets only work on **public** repositories.
> GitHub rejects them on private repositories with a 403. The
> [repositories](../repositories/README.md) module checks this at plan time.

Protect the default branch, require CI and allow squash merges only:

```hcl
rulesets = {
  protect-default-branch = {
    rules = {
      required_linear_history = true
      pull_request = {
        required_approving_review_count = 1
        allowed_merge_methods           = ["squash"]
      }
      required_status_checks = {
        checks = [
          # integration_id 15368 is GitHub Actions: only checks it reports count.
          { context = "ci-ok", integration_id = 15368 },
        ]
      }
    }
  }
}
```

Let a GitHub App bypass the ruleset (find the App ID on its settings page):

```hcl
rulesets = {
  protect-default-branch = {
    bypass_actors = [{ actor_type = "Integration", actor_id = 123456 }]
  }
}
```

Protect release tags from being moved or deleted:

```hcl
rulesets = {
  protect-release-tags = {
    target  = "tag"
    include = ["refs/tags/v*"]
    rules   = { update = true }
  }
}
```

## Team access

`teams` maps a team slug to `pull`, `triage`, `push`, `maintain` or `admin`:

```hcl
teams = {
  platform = "push"
  security = "pull"
}
```

For teams created in the same configuration, also pass the
[organization](../organization/README.md) module's IDs, and use its team keys:

```hcl
team_ids = module.org.team_ids
```

Keys found in `team_ids` use that ID, and Terraform creates the team before
granting access. Other keys are used as slugs of teams that already exist.

- Only the listed teams are managed. Access granted elsewhere isn't removed.
- Removing a team, or setting it to `null`, revokes the access this module
  granted.
- Existing access doesn't need importing: creating the resource sets the
  permission. If you do import it, the provider stores the numeric team ID, so
  put the team in `team_ids` or the next plan replaces the resource.
- Moving a team from a slug to `team_ids` replaces the resource, which briefly
  revokes its access.

GitHub ignores CODEOWNERS entries for teams without write access. If a ruleset
sets `require_code_owner_review = true`, give each owning team `push` or
higher, and make sure the team is visible. Teams are secret by default, so set
`privacy = "closed"` on teams the organization module creates.
The CODEOWNERS file itself belongs in the repository
([ADR 0008](../docs/adr/0008-repository-file-contents-out-of-scope.md)).

## Direct collaborators

`collaborators` maps a GitHub username to `pull`, `triage`, `push`, `maintain`
or `admin`:

```hcl
collaborators = {
  octocat = "push"
}
```

- Only the listed users are managed. Collaborators added elsewhere aren't
  removed.
- Removing a user, or setting them to `null`, removes them from the repository.
- A user who isn't a collaborator yet is sent an invitation. They get access
  once they accept it.
- Import existing collaborators (ID `<repository>:<username>`), so the first
  apply doesn't re-invite them. Use the username's casing as GitHub shows it.

Prefer [team access](#team-access) for organization members: a team is granted
once and its membership is managed in one place. Direct collaborators suit
outside collaborators, who can't join teams.

## Unmanaged access

Teams and collaborators only manage the access they list, so access granted by
hand on GitHub goes unnoticed. With `detect_unmanaged_access = true`, plans
read the repository's teams and direct collaborators and warn about any that
`teams` and `collaborators` don't declare. Nothing is changed:

```text
Warning: Check block assertion failed

example has direct collaborators that collaborators doesn't declare: hubot
(admin). Declare them, or remove their access on GitHub.
```

`-compact-warnings` leaves the message out. `tofu show -json` on a saved plan
has it under `.checks`.

- A team counts as declared under its slug or its name. Teams given by a
  numeric ID can't be matched and are always reported.
- A user or team set to `null` isn't declared, so access they still have is
  reported.
- Permission changes to declared access already show as drift, so the checks
  don't repeat them.
- The token must be able to list the repository's collaborators and teams.
- For a repository that doesn't exist yet, the checks are known after apply.
- Access through organization membership (the base permission) and
  organization owners isn't direct access and isn't reported. The
  [organization](../organization/README.md#unmanaged-access) module checks
  members and teams.

## GitHub App installations

`app_installations` adds the repository to GitHub Apps that are already
installed in the organization. Each key is a name of your choosing, and each
value is the installation ID, the number at the end of the installation's
settings URL (`https://github.com/organizations/<org>/settings/installations/<ID>`):

```hcl
app_installations = {
  renovate = "12345678"
}
```

- The App must already be installed and set to **Only select repositories**.
  Installing an App, and its permissions, are managed on GitHub. An
  installation set to all repositories already includes this one. The
  [repositories](../repositories/README.md) module checks both at plan time.
  This module doesn't.
- **Use a personal access token (classic) with the `repo` scope**, from a user
  with admin access to the repository. The provider can't manage
  installations when it authenticates as a GitHub App.
- Only the listed installations are managed. Others are left alone.
- Removing an installation, or setting it to `null`, removes the repository
  from it, so the App loses access. GitHub doesn't allow an installation with
  no repositories, so removing the last one fails.
- Changing a key or an ID, or renaming the repository, removes the repository
  from the installation and adds it again.
- Import repositories the installation already has (ID
  `<installation ID>:<repository>`), so the first apply doesn't add them again.
- Don't also manage the installation with `github_app_installation_repositories`
  in your own configuration: it removes every repository it doesn't list.

## Deploy keys

`deploy_keys` maps a title to an SSH public key. Keys are read-only unless
`read_only = false`:

```hcl
deploy_keys = {
  ci      = { key = file("keys/ci.pub") }
  release = { key = file("keys/release.pub"), read_only = false }
}
```

- Only the listed keys are managed. Keys added elsewhere aren't removed.
- Removing a key, or setting it to `null`, removes it from the repository.
- Changing `key`, `read_only` or the title replaces the deploy key.
- GitHub doesn't allow a public key on more than one repository, or on a
  repository and a user account. Use a separate key pair for each repository.
- Import existing keys (ID `<repository>:<key ID>`), or the first apply fails
  because the key is already in use.
- Only the public key goes in the configuration and the state. Keep the
  private key out of both.

A deploy key with write access can push to the repository, subject to its
rulesets. A bypass actor with `actor_type = "DeployKey"` lets **every** deploy
key of the repository bypass that ruleset, not just one.

## Labels

`labels` maps a label name to its color and an optional description:

```hcl
labels = {
  needs-triage = { color = "fbca04", description = "Needs evaluation" }
  "type: bug"  = { color = "d73a4a" }
}
```

- Only the listed labels are managed. Others, such as those Dependabot creates,
  are left alone.
- **Labels that already exist must be imported first.** The provider doesn't
  adopt them, so creating one fails. GitHub creates default labels (`bug`,
  `documentation`, `wontfix` and others) in new repositories, so leave those
  out unless you import them:

  ```hcl
  import {
    to = module.repo.github_issue_label.this["wontfix"]
    id = "my-new-repo:wontfix"
  }
  ```

- **Removing a label, or setting it to `null`, deletes it** from GitHub and from
  every issue and pull request that has it.
- Changing a key deletes the old label and creates a new one. To rename the label
  and keep it on its issues, add a `moved` block from the old key to the new one.

## Milestones

`milestones` maps a title to an optional description, due date (`YYYY-MM-DD`)
and state (`open`, the default, or `closed`):

```hcl
milestones = {
  "v2.0" = { description = "Drop the deprecated API", due_date = "2027-03-31" }
  "v1.0" = { state = "closed" }
}
```

- Only the listed milestones are managed. Others are left alone.
- Milestones that already exist must be imported first (ID
  `<owner>/<repository>/<number>`, with the number from the milestone's URL).
- **Removing a milestone, or setting it to `null`, deletes it** from GitHub and
  from every issue and pull request that has it. To finish a milestone, set
  `state = "closed"` instead.
- A milestone closed on GitHub is reopened by the next apply unless its `state`
  is also `closed` here.
- Changing a key deletes the old milestone and creates a new one. To rename the
  milestone and keep it on its issues, add a `moved` block from the old key to
  the new one.
- **A due date can be changed but not removed.** The provider (6.13) fails to
  apply an update that clears `due_date`, including one set on GitHub but not
  here. To remove a due date, clear it on GitHub, run `tofu state rm` on the
  milestone and import it again.

Issues are assigned to milestones on GitHub, not here.

## Environments

`environments` maps the name of a deployment environment to its protection
rules. All of them are optional:

```hcl
environments = {
  staging = {}
  production = {
    reviewers       = { teams = ["platform"], users = [583231] }
    wait_timer      = 10 # minutes
    branch_patterns = ["main"]
    tag_patterns    = ["v*"]
  }
}

team_ids = module.org.team_ids
```

- `reviewers.teams` takes keys of `team_ids` or numeric team IDs, and
  `reviewers.users` takes numeric user IDs (`gh api users/<username> --jq .id`).
  The provider doesn't accept team slugs or usernames. Up to 6 in total, and
  one approval is enough.
- Reviewers need at least read access to the repository. Give it with `teams`
  or `collaborators`. Invited collaborators must accept the invitation first.
- `prevent_self_review = true` stops people approving their own deployments, and
  `can_admins_bypass = false` stops administrators skipping the rules.
- With `branch_patterns` or `tag_patterns`, only matching branches and tags can
  deploy. **With neither, every branch and tag can.** GitHub's "Protected
  branches only" option isn't supported, because it counts classic branch
  protection rules, not rulesets, and allows every branch if there are none.
- Only the listed environments and patterns are managed. Others are left alone,
  so a pattern added on GitHub still lets its branches deploy.
- **Removing an environment, or setting it to `null`, deletes it** with its
  secrets and variables. Changing a key does too, because it creates a new
  environment. A `moved` block doesn't prevent that.
- An environment that already exists doesn't need importing: creating the
  resource replaces its settings. Its branch and tag patterns **must** be
  imported, or the provider shows them as new in every plan:

  ```hcl
  import {
    to = module.repo.github_repository_environment_deployment_policy.this["production:branch:main"]
    id = "my-repo:production:<policy ID>" # gh api repos/<owner>/my-repo/environments/production/deployment-branch-policies
  }
  ```

- If someone removes all of an environment's reviewers on GitHub, the provider
  (6.13) doesn't notice, and the plan shows no changes.

Environment secrets and variables aren't managed, so that secret values stay out
of the state. The `environments` output lists the names, for resources in your
own configuration that need them.

> [!WARNING]
> On private repositories, environments need GitHub Team, and every rule except
> `branch_patterns` and `tag_patterns` needs GitHub Enterprise. On GitHub Team
> the provider **silently ignores** `can_admins_bypass = false` there. The
> [repositories](../repositories/README.md) module checks this at plan time.
> This module doesn't.

## Topics and Dependabot

All three are left as they are on GitHub unless you set them, so existing
repositories plan with no changes.

```hcl
topics                      = ["terraform", "terraform-module"]
vulnerability_alerts        = true
dependabot_security_updates = true
```

- `topics` replaces all of the repository's topics. It must list 1 to 20
  topics; the provider treats an empty list as unset, so it can't remove every
  topic.
- `vulnerability_alerts` turns Dependabot alerts on (`true`) or off (`false`)
  through the `github_repository_vulnerability_alerts` resource (provider
  `>= 6.12`), which replaces the deprecated `vulnerability_alerts` argument on
  `github_repository`. Changing a set value back to `null` destroys that
  resource, and **the provider turns alerts off when it does**. Set `false`
  explicitly if that's what you want, or keep the value.
- `dependabot_security_updates` makes Dependabot open pull requests that fix
  vulnerable dependencies. It needs alerts: the plan fails if
  `vulnerability_alerts` is `false`, and if it's unset, alerts must already be
  on. As with alerts, changing it back to `null` **turns it off**.

## Secret scanning

```hcl
secret_scanning                 = true
secret_scanning_push_protection = true # blocks pushes that contain secrets
```

- Set both or neither: the provider manages them together, and defaulting one
  to `false` could turn protection off.
- Both `null` (the default) leaves them as they are on GitHub, including after
  a value was set.
- They are free on public repositories. Private repositories need a paid plan
  and license, and GitHub rejects the change at apply without them. The
  [repositories](../repositories/README.md) module checks for GitHub Free at
  plan time.
- `advanced_security` isn't managed. A private repository whose GitHub Advanced
  Security status is reported by the API may show a difference in every plan.

## GitHub Actions

Both groups of inputs are left as they are on GitHub unless you set one of
them:

```hcl
# Actions policy
allowed_actions      = "all"
sha_pinning_required = true

# GITHUB_TOKEN
default_workflow_permissions = "read"
```

**Actions policy:** `actions_enabled`, `allowed_actions`,
`github_owned_actions_allowed`, `verified_actions_allowed`,
`action_patterns_allowed` and `sha_pinning_required`.

- Setting any of them manages the whole policy, so `allowed_actions` is then
  required (unless `actions_enabled = false`). The provider can't leave it as
  it is, and defaulting to `"all"` could loosen a stricter policy.
- Actions is enabled unless you set `actions_enabled = false`, which turns it
  off and ignores the other inputs.
- `allowed_actions = "selected"` needs `github_owned_actions_allowed`.
  Verified creators and patterns are off unless set.
- The provider never sends `sha_pinning_required = false`, so it can't turn
  pinning off once it's on. Turn it off on GitHub first.

> [!WARNING]
> Changing the whole group back to `null` **loosens** the policy: the provider
> resets it to Actions enabled with all actions allowed. To stop managing it
> without that, also run `tofu state rm` on the resource before applying.

**Workflow permissions:** `default_workflow_permissions` and
`can_approve_pull_request_reviews`. Setting either manages both, with `"read"`
and `false` for an unset one. Changing both back to `null` resets them to those
values. GitHub can reject a value looser than the organization's setting.

## Destroying a repository

`archive_on_destroy` defaults to `true`, so removing a repository from your configuration archives it on GitHub instead of deleting it. The archived repository keeps its name: creating a repository with the same name later fails until you unarchive it (and import it) or delete it by hand. Set `archive_on_destroy = false` to delete repositories on destroy.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.8.0 |
| github | ~> 6.13 |

## Providers

| Name | Version |
| ---- | ------- |
| github | ~> 6.13 |

## Resources

| Name | Type |
| ---- | ---- |
| [github_actions_repository_permissions.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/actions_repository_permissions) | resource |
| [github_app_installation_repository.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/app_installation_repository) | resource |
| [github_issue_label.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/issue_label) | resource |
| [github_repository.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository) | resource |
| [github_repository_collaborator.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_collaborator) | resource |
| [github_repository_dependabot_security_updates.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_dependabot_security_updates) | resource |
| [github_repository_deploy_key.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_deploy_key) | resource |
| [github_repository_environment.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_environment) | resource |
| [github_repository_environment_deployment_policy.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_environment_deployment_policy) | resource |
| [github_repository_milestone.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_milestone) | resource |
| [github_repository_ruleset.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_ruleset) | resource |
| [github_repository_vulnerability_alerts.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/repository_vulnerability_alerts) | resource |
| [github_team_repository.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/team_repository) | resource |
| [github_workflow_repository_permissions.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/workflow_repository_permissions) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| repository\_name | The name of the repository | `string` | n/a | yes |
| action\_patterns\_allowed | Patterns of other actions that may run, such as "my-org/*". Used only when allowed\_actions = "selected". Defaults to none. | `set(string)` | `null` | no |
| actions\_enabled | Whether GitHub Actions is enabled. Setting this or any of the next five inputs makes the module manage the repository's Actions policy, with Actions enabled unless this is false. All null (the default) leaves the policy as it is on GitHub. Changing them all back to null resets the policy to enabled with all actions allowed, because the provider does that when it stops managing it. | `bool` | `null` | no |
| allow\_auto\_merge | Whether pull requests can be set to merge automatically once requirements are met | `bool` | `false` | no |
| allow\_merge\_commit | Whether merge commits are allowed | `bool` | `false` | no |
| allow\_rebase\_merge | Whether rebase merge is allowed | `bool` | `false` | no |
| allow\_squash\_merge | Whether squash merge is allowed | `bool` | `true` | no |
| allow\_update\_branch | Whether to suggest updating pull request branches that are behind the base branch | `bool` | `false` | no |
| allowed\_actions | Which actions may run: all, local\_only or selected. Required when the Actions policy is managed, unless actions\_enabled is false. | `string` | `null` | no |
| app\_installations | GitHub App installations to add the repository to: a name of your choosing,<br/>such as the App's slug, to the installation ID. Each installation must<br/>already exist and be set to selected repositories. Installations not listed<br/>are left alone, and a null ID is not managed. Removing one removes the<br/>repository from the installation. Needs a personal access token: the<br/>provider can't do this when it authenticates as a GitHub App. | `map(string)` | `{}` | no |
| archive\_on\_destroy | Whether to archive the repository instead of deleting it on destroy | `bool` | `true` | no |
| archived | Whether the repository is archived | `bool` | `false` | no |
| can\_approve\_pull\_request\_reviews | Whether GitHub Actions can create and approve pull requests. See default\_workflow\_permissions. | `bool` | `null` | no |
| collaborators | Direct collaborators: GitHub username to permission, one of pull, triage,<br/>push, maintain or admin. Collaborators not listed are left alone. A null<br/>permission means no access is managed for that user. A user who isn't a<br/>collaborator yet is sent an invitation. | `map(string)` | `{}` | no |
| default\_workflow\_permissions | Default GITHUB\_TOKEN permissions: read or write. Setting this or can\_approve\_pull\_request\_reviews makes the module manage both, using "read" and false for an unset one. Both null (the default) leaves them as they are on GitHub. Changing them back to null resets them to "read" and false. | `string` | `null` | no |
| delete\_branch\_on\_merge | Whether head branches are deleted automatically after pull requests are merged | `bool` | `false` | no |
| dependabot\_security\_updates | Whether Dependabot opens pull requests that fix vulnerable dependencies. Needs Dependabot alerts (vulnerability\_alerts). null (the default) leaves it as it is on GitHub. Changing a set value back to null turns it off, because the provider disables it when it stops managing it. | `bool` | `null` | no |
| deploy\_keys | Deploy keys, keyed by title: an SSH public key and whether it is read-only<br/>(the default). Keys not listed are left alone. A null key is not managed.<br/>Changing a key or read\_only replaces the deploy key. GitHub rejects a<br/>public key that is already used by another repository or by a user. | <pre>map(object({<br/>    key       = string<br/>    read_only = optional(bool, true)<br/>  }))</pre> | `{}` | no |
| description | Description of the repository | `string` | `""` | no |
| detect\_unmanaged\_access | Warn at plan about direct collaborators and teams with access to the<br/>repository that collaborators and teams don't declare, such as access<br/>granted by hand. Nothing is changed. Plans then read the repository's<br/>collaborators and teams, so the token must be able to list them. | `bool` | `false` | no |
| environments | Deployment environments to manage, keyed by name. Environments not listed<br/>are left alone. A null environment is not managed. wait\_timer is in minutes.<br/>reviewers.teams takes keys of team\_ids or numeric team IDs, and<br/>reviewers.users takes numeric user IDs. branch\_patterns and tag\_patterns<br/>limit which branches and tags can deploy: with neither, all of them can.<br/>Removing a managed environment deletes it from GitHub, with its secrets and<br/>variables. | <pre>map(object({<br/>    wait_timer          = optional(number, 0)<br/>    can_admins_bypass   = optional(bool, true)<br/>    prevent_self_review = optional(bool, false)<br/>    reviewers = optional(object({<br/>      teams = optional(set(string), [])<br/>      users = optional(set(number), [])<br/>    }), {})<br/>    branch_patterns = optional(set(string), [])<br/>    tag_patterns    = optional(set(string), [])<br/>  }))</pre> | `{}` | no |
| github\_owned\_actions\_allowed | Whether actions owned by GitHub may run. Required when allowed\_actions = "selected", otherwise ignored. | `bool` | `null` | no |
| gitignore\_template | The gitignore template to use | `string` | `""` | no |
| has\_discussions | Whether discussions are enabled | `bool` | `true` | no |
| has\_issues | Whether issues are enabled | `bool` | `true` | no |
| has\_projects | Whether projects are enabled | `bool` | `false` | no |
| has\_wiki | Whether the wiki is enabled | `bool` | `false` | no |
| is\_private | Whether the repository is private | `bool` | `true` | no |
| is\_template | Whether the repository is a template | `bool` | `false` | no |
| labels | Issue labels to manage, keyed by label name. Labels not listed are left<br/>alone. A null label is not managed. Labels that already exist must be<br/>imported first, including GitHub's default labels (such as bug and<br/>wontfix). Removing a managed label deletes it from GitHub, and from every<br/>issue and pull request that has it. | <pre>map(object({<br/>    color       = string<br/>    description = optional(string, "")<br/>  }))</pre> | `{}` | no |
| license\_template | The license template to use | `string` | `""` | no |
| merge\_commit\_message | Body of merge commits: PR\_BODY, PR\_TITLE or BLANK. The default is GitHub's. | `string` | `"PR_TITLE"` | no |
| merge\_commit\_title | Title of merge commits: PR\_TITLE or MERGE\_MESSAGE. MERGE\_MESSAGE needs merge\_commit\_message = "PR\_TITLE". The default is GitHub's. | `string` | `"MERGE_MESSAGE"` | no |
| milestones | Milestones to manage, keyed by title. Milestones not listed are left alone.<br/>A null milestone is not managed. due\_date is YYYY-MM-DD, and state is open<br/>(the default) or closed. Milestones that already exist must be imported<br/>first. Removing a managed milestone deletes it from GitHub, and from every<br/>issue and pull request that has it: set state to closed to keep it. | <pre>map(object({<br/>    description = optional(string, "")<br/>    due_date    = optional(string)<br/>    state       = optional(string, "open")<br/>  }))</pre> | `{}` | no |
| rulesets | Repository rulesets, keyed by ruleset name. Each ruleset targets branches<br/>(default) or tags. `include` defaults to the default branch for branch<br/>rulesets and to all tags for tag rulesets. Rulesets on private<br/>repositories need a paid GitHub plan. | <pre>map(object({<br/>    target      = optional(string, "branch")<br/>    enforcement = optional(string, "active")<br/>    include     = optional(list(string))<br/>    exclude     = optional(list(string), [])<br/>    bypass_actors = optional(list(object({<br/>      actor_type  = string<br/>      actor_id    = optional(number)<br/>      bypass_mode = optional(string, "always")<br/>    })), [])<br/>    # BEGIN shared-rules-type<br/>    rules = optional(object({<br/>      creation                = optional(bool)<br/>      update                  = optional(bool)<br/>      deletion                = optional(bool, true)<br/>      non_fast_forward        = optional(bool, true)<br/>      required_linear_history = optional(bool)<br/>      required_signatures     = optional(bool)<br/>      pull_request = optional(object({<br/>        required_approving_review_count   = optional(number, 1)<br/>        dismiss_stale_reviews_on_push     = optional(bool, true)<br/>        require_code_owner_review         = optional(bool, false)<br/>        require_last_push_approval        = optional(bool, false)<br/>        required_review_thread_resolution = optional(bool, true)<br/>        allowed_merge_methods             = optional(list(string))<br/>      }))<br/>      required_status_checks = optional(object({<br/>        strict                   = optional(bool, false)<br/>        do_not_enforce_on_create = optional(bool, false)<br/>        checks = list(object({<br/>          context        = string<br/>          integration_id = optional(number)<br/>        }))<br/>      }))<br/>    }), {})<br/>    # END shared-rules-type<br/>  }))</pre> | `{}` | no |
| secret\_scanning | Whether secret scanning is enabled. Set it together with secret\_scanning\_push\_protection, or leave both null (the default) to leave them as they are on GitHub. Private repositories need a paid GitHub plan and license. | `bool` | `null` | no |
| secret\_scanning\_push\_protection | Whether pushes that contain secrets are blocked. Set it together with secret\_scanning. | `bool` | `null` | no |
| sha\_pinning\_required | Whether actions must be pinned to a full-length commit SHA. The provider can't turn this off once it is on: false only works where it is already off. | `bool` | `null` | no |
| squash\_merge\_commit\_message | Body of squash merge commits: PR\_BODY, COMMIT\_MESSAGES or BLANK. The default is GitHub's. | `string` | `"COMMIT_MESSAGES"` | no |
| squash\_merge\_commit\_title | Title of squash merge commits: PR\_TITLE or COMMIT\_OR\_PR\_TITLE. COMMIT\_OR\_PR\_TITLE needs squash\_merge\_commit\_message = "COMMIT\_MESSAGES". The default is GitHub's. | `string` | `"COMMIT_OR_PR_TITLE"` | no |
| team\_ids | Team IDs by key, normally the organization module's team\_ids output. Keys of teams found here use that ID, which also makes Terraform create the team first. Other keys are used as team slugs. | `map(string)` | `{}` | no |
| teams | Team access to the repository: team slug (or a key of team\_ids) to<br/>permission, one of pull, triage, push, maintain or admin. Access granted<br/>outside this map is left alone. A null permission means no access is<br/>managed for that team. Code owners need push or higher. | `map(string)` | `{}` | no |
| topics | The repository's topics. null (the default) leaves them as they are on GitHub. When set, it replaces all topics. | `set(string)` | `null` | no |
| verified\_actions\_allowed | Whether Marketplace actions by verified creators may run. Used only when allowed\_actions = "selected". Defaults to false. | `bool` | `null` | no |
| vulnerability\_alerts | Whether Dependabot alerts are enabled. null (the default) leaves them as they are on GitHub. Changing a set value back to null turns alerts off, because the provider disables them when it stops managing them. | `bool` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| app\_installations | Map of app installation (key of var.app\_installations) to its installation ID |
| collaborators | Map of direct collaborator (key of var.collaborators) to the permission they are granted |
| deploy\_keys | Map of deploy key title to whether it is read-only |
| environments | Names of the managed environments. Use these to add environment secrets and variables, so that the environment is created first. |
| html\_url | The URL of the repository on GitHub |
| labels | Map of managed label name to its color |
| milestones | Map of managed milestone title to its number |
| repository\_id | The ID of the repository |
| repository\_name | The name of the repository |
| ruleset\_ids | Map of ruleset name to GitHub ruleset ID |
| teams | Map of team (key of var.teams) to the permission it is granted |
<!-- END_TF_DOCS -->
