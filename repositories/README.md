# Repositories module

Manages many repositories from shared **profiles**, so that settings, rulesets,
team and collaborator access, app installations, labels, milestones and environments are defined once and applied to every repository that needs them. Each
repository picks the profiles it uses and can override anything. It calls the
[repository](../repository/README.md) module once per repository.

## Usage

```hcl
module "repos" {
  source = "git::https://github.com/inatick/terraform-github-modules.git//repositories?ref=v2.0.0"

  owner            = "my-org"
  default_profiles = ["base"] # applied to every repository first

  profiles = {
    base = {
      settings = { delete_branch_on_merge = true, allow_update_branch = true }
      rulesets = {
        protect-default-branch = {
          rules = { pull_request = { required_approving_review_count = 1 } }
        }
      }
    }
    ci-gated = {
      rulesets = {
        protect-default-branch = { # same name: replaces base's version
          rules = {
            pull_request           = { required_approving_review_count = 1 }
            required_status_checks = { checks = [{ context = "ci-ok" }] }
          }
        }
      }
    }
    public-module = {
      settings = { is_private = false, has_discussions = true }
    }
  }

  repositories = {
    terraform-modules = {
      description = "OpenTofu modules"
      profiles    = ["ci-gated", "public-module"]
    }
    api-service = {
      description = "The API service"
      profiles    = ["ci-gated"]
    }
    scratch = {
      description = "Experiments"
      settings    = { has_wiki = true }                 # per-repository override
      rulesets    = { protect-default-branch = null }   # opt out of an inherited ruleset
    }
  }
}
```

Each key of `repositories` is the repository name. `settings` takes any input
of the repository module except `repository_name`, `description`, `rulesets`,
`teams`, `team_ids`, `collaborators`, `app_installations`, `labels`, `milestones`, `environments` and `deploy_keys`. Settings that no layer sets use the repository module's defaults
(private, squash merge only, archive on destroy, and so on).

## How profiles are merged

Each repository is built from layers, applied in order. Later layers win.

| Layer | `settings` | `rulesets` | `teams` | `labels` |
|-------|------------|------------|---------|----------|
| 1. `default_profiles`, in list order | merged key by key | merged by ruleset name | merged by team | merged by name |
| 2. the repository's `profiles`, in list order | merged key by key | merged by name. The same name **replaces the whole ruleset**. | merged by team. The later permission wins. | merged by name. The same name **replaces the whole label**. |
| 3. the repository's own `settings`, `rulesets`, `teams` and `labels` | merged key by key | merged by name. `null` **removes** an inherited ruleset. | merged by team. `null` **removes** inherited access. | merged by name. `null` **removes** an inherited label. |

- `collaborators` are merged by username, like `teams`: the later permission
  wins, and `null` removes inherited access.
- `app_installations` are merged by name, like `teams`: the later ID wins,
  and `null` removes an inherited one.
- `milestones` are merged by title, like `labels`: the same title replaces the
  whole milestone, and `null` removes an inherited one.
- `environments` are merged by name, like `labels`: the same name replaces the
  whole environment, and `null` removes an inherited one.
- `deploy_keys` aren't merged: only a repository can set them, not a profile.
- A layer that leaves a setting unset doesn't change it. In the example,
  `ci-gated` sets no settings, so `terraform-modules` keeps `base`'s
  `delete_branch_on_merge = true`.
- Rulesets are replaced as a whole, never merged rule by rule, so a plan
  always shows a ruleset exactly as one layer defines it. To share variants of
  a ruleset, define each variant in its own profile, as `base` and `ci-gated`
  do.
- An unknown profile name fails the plan and names the profile.

The `resolved` output shows each repository's effective configuration: the
profiles applied, the merged settings, the rulesets, the teams, the
collaborators, the app installations, the labels, the milestones, the environments and the
deploy keys. Use it to review what
a profile change will do:

```bash
tofu console <<< 'module.repos.resolved["api-service"]'
```

## Team access

Profiles and repositories can set `teams`, a map of team slug to permission:

```hcl
profiles = {
  base = { teams = { platform = "push", security = "pull" } }
}

repositories = {
  api-service = { teams = { platform = "maintain" } } # raises platform's access
  scratch     = { teams = { security = null } }       # opts out
}

team_ids = module.org.team_ids
```

Pass `team_ids` when the [organization](../organization/README.md) module
creates the teams in the same configuration, and use its team keys in `teams`.
Don't use `depends_on = [module.org]` for this. It defers the plan lookup to
apply whenever `module.org` has changes: the GitHub Free check then runs only at
apply, and with `on_unsupported_rulesets = "skip"` the plan fails. The
[repository](../repository/README.md#team-access) module describes the rest.

## Direct collaborators

Profiles and repositories can set `collaborators`, a map of GitHub username to
permission:

```hcl
profiles = {
  vendor = { collaborators = { vendor-admin = "admin", vendor-dev = "push" } }
}

repositories = {
  infra   = { profiles = ["vendor"], collaborators = { vendor-dev = "maintain" } }
  sandbox = { profiles = ["vendor"], collaborators = { vendor-admin = null } } # opts out
}
```

The [repository](../repository/README.md#direct-collaborators) module describes
invitations and importing existing collaborators.

## Unmanaged access

`detect_unmanaged_access` is a setting, so a profile can turn it on, for
example a default profile for every repository:

```hcl
profiles = {
  base = { settings = { detect_unmanaged_access = true } }
}
```

Plans then warn about teams and direct collaborators that a repository grants
access to but doesn't declare. The
[repository](../repository/README.md#unmanaged-access) module describes the
checks.

## GitHub App installations

Profiles and repositories can set `app_installations`, a map of a name of your
choosing to the ID of an App installation in the organization:

```hcl
profiles = {
  base = { app_installations = { renovate = "12345678" } }
}

repositories = {
  archive = { app_installations = { renovate = null } } # opts out
}
```

When any repository lists one, the module reads the organization's
installations and fails the plan if an ID isn't installed in the organization,
or if the installation is set to all repositories. Listing installations needs
an organization owner, and the [repository](../repository/README.md#github-app-installations)
module explains why apply needs a personal access token (classic), not GitHub
App authentication.

Removing an installation from a profile removes every repository that inherits
it from that installation.

## Deploy keys

Repositories, not profiles, set `deploy_keys`, a map of title to SSH public
key. GitHub doesn't allow a key on more than one repository, so a profile
couldn't share one, and the plan fails if two repositories list the same key:

```hcl
repositories = {
  api-service = {
    deploy_keys = { ci = { key = file("keys/api-service-ci.pub") } } # read-only
  }
}
```

The [repository](../repository/README.md#deploy-keys) module describes write
access and importing existing keys.

## Labels

Profiles and repositories can set `labels`:

```hcl
profiles = {
  triage = {
    labels = {
      needs-triage = { color = "fbca04", description = "Needs evaluation" }
      needs-info   = { color = "d876e3", description = "Waiting on reporter" }
    }
  }
}

repositories = {
  api-service = { profiles = ["triage"], labels = { needs-info = null } } # opts out
}
```

Removing a label from a profile **deletes it** from every repository that
inherits it. A label that already exists in a repository must be imported first:

```hcl
import {
  to = module.repos.module.repository["api-service"].github_issue_label.this["needs-triage"]
  id = "api-service:needs-triage"
}
```

See the [repository](../repository/README.md#labels) module.

## Milestones

Profiles and repositories can set `milestones`. A profile suits milestones that
several repositories share, such as a quarter or a joint release:

```hcl
profiles = {
  roadmap = { milestones = { "2027 Q1" = { due_date = "2027-03-31" } } }
}

repositories = {
  api-service = { profiles = ["roadmap"], milestones = { "v2.0" = {} } }
  docs        = { profiles = ["roadmap"], milestones = { "2027 Q1" = null } } # opts out
}
```

GitHub has no organization milestones, so each repository gets its own copy.
Removing a milestone from a profile **deletes it** from every repository that
inherits it, so set `state = "closed"` when it's finished. The
[repository](../repository/README.md#milestones) module describes importing
existing milestones and removing due dates.

## Environments

Profiles and repositories can set `environments`:

```hcl
profiles = {
  deployable = {
    environments = {
      staging    = {}
      production = { branch_patterns = ["main"] }
    }
  }
}

repositories = {
  api-service = { profiles = ["deployable"] }
  website = {
    profiles     = ["deployable"]
    environments = { production = { tag_patterns = ["v*"] }, staging = null } # replaces one, opts out of the other
  }
}
```

An environment is replaced as a whole: `website`'s production accepts only
`v*` tags, not `main`. Removing an environment from a profile **deletes it**,
with its secrets and variables, from every repository that inherits it. The
[repository](../repository/README.md#environments) module describes each rule,
reviewers and existing environments.

## GitHub Actions

Profiles can set the Actions policy and workflow permissions like any other
setting, and repositories override single keys:

```hcl
profiles = {
  base = {
    settings = {
      allowed_actions              = "all"
      sha_pinning_required         = true
      default_workflow_permissions = "read"
    }
  }
}

repositories = {
  docs = { settings = { actions_enabled = false } }
}
```

Removing these settings from a profile resets the Actions policy of every
repository that used them to all actions allowed. See the
[repository](../repository/README.md#github-actions) module.

## GitHub Free

On GitHub Free, rulesets only work on public repositories. GitHub rejects them
on private repositories with a 403 at apply time. This module looks up the
organization's plan and catches this at **plan** time instead:

- `on_unsupported_rulesets = "fail"` (default): the plan fails and names every
  private repository that has rulesets. Make the repository public, remove its
  rulesets, upgrade the plan, or use `"skip"`.
- `on_unsupported_rulesets = "skip"`: the rulesets of those repositories are
  dropped, and the `skipped_rulesets` output lists them.

Failing is the default because silently skipping would leave you thinking a
repository is protected when it isn't. Repository settings in profiles work on
every plan.

Secret scanning and push protection have the same limit. Turning either on for a
private repository on GitHub Free fails the plan and names the repository. If it
inherits them from a profile, set both to `false` there: on GitHub Free the
module then leaves them out, because they are already off. The module can't
check licenses on paid plans.

Environments have plan limits too, also checked at plan time. Override or
remove the environment in the repositories the error names:

| Private repositories on | Environments | Reviewers, wait timer, self-review and admin bypass rules |
|-------------------------|--------------|-----------------------------------------------------------|
| GitHub Free | no | no |
| GitHub Team | yes, with `branch_patterns` and `tag_patterns` | no |
| GitHub Enterprise | yes | yes |

Public repositories can use all of them on every plan.

## Moving existing repositories into this module

If you already manage repositories with `module "repo"` calls, add `moved`
blocks so they aren't recreated. Recreating would **archive** them, because
`archive_on_destroy` defaults to `true`.

```hcl
moved {
  from = module.repo["api-service"].github_repository.this
  to   = module.repos.module.repository["api-service"].github_repository.this
}
```

Check that the plan says `has moved to` and doesn't create or destroy any
repository.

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

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| owner | The organization that owns the repositories. Its GitHub plan is looked up to check that rulesets are supported. | `string` | n/a | yes |
| repositories | Repositories to manage, keyed by repository name. Each one inherits<br/>default\_profiles, then its own profiles (later profiles win), then its own<br/>settings, rulesets, teams, collaborators, app installations, labels,<br/>milestones and environments. Set a ruleset, team, collaborator, app<br/>installation, label, milestone or environment to null to remove an<br/>inherited one. Deploy keys are set per repository, not in profiles. | <pre>map(object({<br/>    description = optional(string)<br/>    profiles    = optional(list(string), [])<br/>    # BEGIN settings-type<br/>    settings = optional(object({<br/>      archived                         = optional(bool)<br/>      is_private                       = optional(bool)<br/>      allow_squash_merge               = optional(bool)<br/>      allow_merge_commit               = optional(bool)<br/>      allow_rebase_merge               = optional(bool)<br/>      allow_auto_merge                 = optional(bool)<br/>      allow_update_branch              = optional(bool)<br/>      delete_branch_on_merge           = optional(bool)<br/>      archive_on_destroy               = optional(bool)<br/>      has_issues                       = optional(bool)<br/>      has_discussions                  = optional(bool)<br/>      has_projects                     = optional(bool)<br/>      has_wiki                         = optional(bool)<br/>      is_template                      = optional(bool)<br/>      gitignore_template               = optional(string)<br/>      license_template                 = optional(string)<br/>      merge_commit_title               = optional(string)<br/>      merge_commit_message             = optional(string)<br/>      squash_merge_commit_title        = optional(string)<br/>      squash_merge_commit_message      = optional(string)<br/>      vulnerability_alerts             = optional(bool)<br/>      dependabot_security_updates      = optional(bool)<br/>      secret_scanning                  = optional(bool)<br/>      secret_scanning_push_protection  = optional(bool)<br/>      topics                           = optional(set(string))<br/>      actions_enabled                  = optional(bool)<br/>      allowed_actions                  = optional(string)<br/>      github_owned_actions_allowed     = optional(bool)<br/>      verified_actions_allowed         = optional(bool)<br/>      action_patterns_allowed          = optional(set(string))<br/>      sha_pinning_required             = optional(bool)<br/>      default_workflow_permissions     = optional(string)<br/>      can_approve_pull_request_reviews = optional(bool)<br/>      detect_unmanaged_access          = optional(bool)<br/>    }), {})<br/>    # END settings-type<br/>    # BEGIN shared-ruleset-type<br/>    rulesets = optional(map(object({<br/>      target      = optional(string, "branch")<br/>      enforcement = optional(string, "active")<br/>      include     = optional(list(string))<br/>      exclude     = optional(list(string), [])<br/>      bypass_actors = optional(list(object({<br/>        actor_type  = string<br/>        actor_id    = optional(number)<br/>        bypass_mode = optional(string, "always")<br/>      })), [])<br/>      # BEGIN shared-rules-type<br/>      rules = optional(object({<br/>        creation                = optional(bool)<br/>        update                  = optional(bool)<br/>        deletion                = optional(bool, true)<br/>        non_fast_forward        = optional(bool, true)<br/>        required_linear_history = optional(bool)<br/>        required_signatures     = optional(bool)<br/>        pull_request = optional(object({<br/>          required_approving_review_count   = optional(number, 1)<br/>          dismiss_stale_reviews_on_push     = optional(bool, true)<br/>          require_code_owner_review         = optional(bool, false)<br/>          require_last_push_approval        = optional(bool, false)<br/>          required_review_thread_resolution = optional(bool, true)<br/>          allowed_merge_methods             = optional(list(string))<br/>        }))<br/>        required_status_checks = optional(object({<br/>          strict                   = optional(bool, false)<br/>          do_not_enforce_on_create = optional(bool, false)<br/>          checks = list(object({<br/>            context        = string<br/>            integration_id = optional(number)<br/>          }))<br/>        }))<br/>      }), {})<br/>      # END shared-rules-type<br/>    })), {})<br/>    # END shared-ruleset-type<br/>    # Team slug (or key of team_ids) to permission.<br/>    teams = optional(map(string), {})<br/>    # GitHub username to permission.<br/>    collaborators = optional(map(string), {})<br/>    # Name of your choosing to GitHub App installation ID.<br/>    app_installations = optional(map(string), {})<br/>    # Title to deploy key. Per repository only: GitHub doesn't allow a<br/>    # public key on more than one repository, so profiles can't set these.<br/>    deploy_keys = optional(map(object({<br/>      key       = string<br/>      read_only = optional(bool, true)<br/>    })), {})<br/>    # BEGIN shared-label-type<br/>    labels = optional(map(object({<br/>      color       = string<br/>      description = optional(string, "")<br/>    })), {})<br/>    # END shared-label-type<br/>    # BEGIN shared-milestone-type<br/>    milestones = optional(map(object({<br/>      description = optional(string, "")<br/>      due_date    = optional(string)<br/>      state       = optional(string, "open")<br/>    })), {})<br/>    # END shared-milestone-type<br/>    # BEGIN shared-environment-type<br/>    environments = optional(map(object({<br/>      wait_timer          = optional(number, 0)<br/>      can_admins_bypass   = optional(bool, true)<br/>      prevent_self_review = optional(bool, false)<br/>      reviewers = optional(object({<br/>        teams = optional(set(string), [])<br/>        users = optional(set(number), [])<br/>      }), {})<br/>      branch_patterns = optional(set(string), [])<br/>      tag_patterns    = optional(set(string), [])<br/>    })), {})<br/>    # END shared-environment-type<br/>  }))</pre> | n/a | yes |
| default\_profiles | Profiles applied to every repository, in order, before the repository's own profiles. | `list(string)` | `[]` | no |
| on\_unsupported\_rulesets | What to do when the organization is on the GitHub Free plan and a private<br/>repository has rulesets, which GitHub rejects on Free. "fail" (default)<br/>fails the plan and names the repositories. "skip" drops those rulesets. | `string` | `"fail"` | no |
| profiles | Named, reusable repository configuration. Each profile can set repository settings, rulesets, team access, collaborators, app installations, labels, milestones and environments. | <pre>map(object({<br/>    # BEGIN settings-type: one attribute per repository/ input, except<br/>    # repository_name, description, rulesets, teams, team_ids, labels,<br/>    # milestones, environments and app_installations<br/>    # (scripts/check-type-drift.py).<br/>    settings = optional(object({<br/>      archived                         = optional(bool)<br/>      is_private                       = optional(bool)<br/>      allow_squash_merge               = optional(bool)<br/>      allow_merge_commit               = optional(bool)<br/>      allow_rebase_merge               = optional(bool)<br/>      allow_auto_merge                 = optional(bool)<br/>      allow_update_branch              = optional(bool)<br/>      delete_branch_on_merge           = optional(bool)<br/>      archive_on_destroy               = optional(bool)<br/>      has_issues                       = optional(bool)<br/>      has_discussions                  = optional(bool)<br/>      has_projects                     = optional(bool)<br/>      has_wiki                         = optional(bool)<br/>      is_template                      = optional(bool)<br/>      gitignore_template               = optional(string)<br/>      license_template                 = optional(string)<br/>      merge_commit_title               = optional(string)<br/>      merge_commit_message             = optional(string)<br/>      squash_merge_commit_title        = optional(string)<br/>      squash_merge_commit_message      = optional(string)<br/>      vulnerability_alerts             = optional(bool)<br/>      dependabot_security_updates      = optional(bool)<br/>      secret_scanning                  = optional(bool)<br/>      secret_scanning_push_protection  = optional(bool)<br/>      topics                           = optional(set(string))<br/>      actions_enabled                  = optional(bool)<br/>      allowed_actions                  = optional(string)<br/>      github_owned_actions_allowed     = optional(bool)<br/>      verified_actions_allowed         = optional(bool)<br/>      action_patterns_allowed          = optional(set(string))<br/>      sha_pinning_required             = optional(bool)<br/>      default_workflow_permissions     = optional(string)<br/>      can_approve_pull_request_reviews = optional(bool)<br/>      detect_unmanaged_access          = optional(bool)<br/>    }), {})<br/>    # END settings-type<br/>    # BEGIN shared-ruleset-type<br/>    rulesets = optional(map(object({<br/>      target      = optional(string, "branch")<br/>      enforcement = optional(string, "active")<br/>      include     = optional(list(string))<br/>      exclude     = optional(list(string), [])<br/>      bypass_actors = optional(list(object({<br/>        actor_type  = string<br/>        actor_id    = optional(number)<br/>        bypass_mode = optional(string, "always")<br/>      })), [])<br/>      # BEGIN shared-rules-type<br/>      rules = optional(object({<br/>        creation                = optional(bool)<br/>        update                  = optional(bool)<br/>        deletion                = optional(bool, true)<br/>        non_fast_forward        = optional(bool, true)<br/>        required_linear_history = optional(bool)<br/>        required_signatures     = optional(bool)<br/>        pull_request = optional(object({<br/>          required_approving_review_count   = optional(number, 1)<br/>          dismiss_stale_reviews_on_push     = optional(bool, true)<br/>          require_code_owner_review         = optional(bool, false)<br/>          require_last_push_approval        = optional(bool, false)<br/>          required_review_thread_resolution = optional(bool, true)<br/>          allowed_merge_methods             = optional(list(string))<br/>        }))<br/>        required_status_checks = optional(object({<br/>          strict                   = optional(bool, false)<br/>          do_not_enforce_on_create = optional(bool, false)<br/>          checks = list(object({<br/>            context        = string<br/>            integration_id = optional(number)<br/>          }))<br/>        }))<br/>      }), {})<br/>      # END shared-rules-type<br/>    })), {})<br/>    # END shared-ruleset-type<br/>    # Team slug (or key of team_ids) to permission.<br/>    teams = optional(map(string), {})<br/>    # GitHub username to permission.<br/>    collaborators = optional(map(string), {})<br/>    # Name of your choosing to GitHub App installation ID.<br/>    app_installations = optional(map(string), {})<br/>    # BEGIN shared-label-type<br/>    labels = optional(map(object({<br/>      color       = string<br/>      description = optional(string, "")<br/>    })), {})<br/>    # END shared-label-type<br/>    # BEGIN shared-milestone-type<br/>    milestones = optional(map(object({<br/>      description = optional(string, "")<br/>      due_date    = optional(string)<br/>      state       = optional(string, "open")<br/>    })), {})<br/>    # END shared-milestone-type<br/>    # BEGIN shared-environment-type<br/>    environments = optional(map(object({<br/>      wait_timer          = optional(number, 0)<br/>      can_admins_bypass   = optional(bool, true)<br/>      prevent_self_review = optional(bool, false)<br/>      reviewers = optional(object({<br/>        teams = optional(set(string), [])<br/>        users = optional(set(number), [])<br/>      }), {})<br/>      branch_patterns = optional(set(string), [])<br/>      tag_patterns    = optional(set(string), [])<br/>    })), {})<br/>    # END shared-environment-type<br/>  }))</pre> | `{}` | no |
| team\_ids | Team IDs by key, normally the organization module's team\_ids output. Keys of teams found here use that ID, which also makes Terraform create the team first. Other keys are used as team slugs. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| repositories | Map of repository name to its ID, name, URL, ruleset IDs, team and collaborator permissions, app installation IDs, label colors, deploy keys (title to read-only), milestone numbers and environment names |
| resolved | The effective configuration of each repository after merging its profiles: description, profiles applied, settings (unset settings use the repository module defaults), rulesets, teams, collaborators, app installations, labels, deploy keys, milestones and environments |
| skipped\_rulesets | Repositories whose rulesets were dropped because on\_unsupported\_rulesets = "skip" and the organization is on GitHub Free |
<!-- END_TF_DOCS -->
