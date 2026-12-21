# Organization module

Manages organization-level settings, teams and team memberships, and
organization rulesets. Planning fails early if `org_name` does not exist.

## Usage

```hcl
module "org" {
  source   = "git::https://github.com/inatick/terraform-github-modules.git//organization?ref=v2.0.0"
  org_name = "my-org"

  settings = {
    billing_email                   = "billing@example.com"
    members_can_create_repositories = false
  }

  teams = {
    engineering = {
      description = "Engineering team"
      members     = ["user1", "user2"]
      maintainers = ["lead1"]
    }
  }
}
```

`settings.billing_email` is required by the GitHub provider.

A team's `members` get the member role and its `maintainers` the maintainer
role. Moving a user from one list to the other changes their role in place.

## Organization rulesets

> [!IMPORTANT]
> Organization rulesets need **GitHub Team** or above. On GitHub Free the API
> rejects them.

One organization ruleset applies to many repositories, chosen by name pattern
or by ID. `rulesets` takes the same attributes and the same `rules` object as
the [repository module's rulesets](../repository/README.md#rulesets), plus:

| Attribute | Default | Notes |
|-----------|---------|-------|
| `repository_name` | `{ include = ["~ALL"] }` | `include` and `exclude` name patterns, and `protected` (whether matching repositories can be renamed or deleted). |
| `repository_id` | none | A list of repository IDs. Set this or `repository_name`, not both. |

```hcl
rulesets = {
  protect-default-branches = {
    # Every repository except sandboxes.
    repository_name = { include = ["~ALL"], exclude = ["sandbox-*"] }
    rules = {
      pull_request = { required_approving_review_count = 1 }
    }
  }
}
```

### Organization rulesets or profiles?

On GitHub Team, use both:

- **Organization rulesets** for rules that apply everywhere, for example "the
  default branch of every repository can't be deleted or force-pushed, and
  needs a pull request".
- **Profiles** in the [repositories](../repositories/README.md) module for
  repository settings, which organization rulesets can't set, and for rules
  that apply to only some repositories.

On GitHub Free, profiles are the only option, and their rulesets only take
effect on public repositories.

## Unmanaged access

Team memberships only manage the users they list, and organization membership
is only managed with `manage_members` (below), so people added by hand on
GitHub go unnoticed. With
`detect_unmanaged_access = true`, plans warn about:

- teams that `teams` doesn't declare
- members of a declared team that it doesn't list (immediate members only:
  members of a child team belong to that team)

With `known_members` as well, plans also warn about:

- organization members that neither a team nor `known_members` declares
- members whose role differs: owners that aren't in `known_members.admins`,
  and `known_members.admins` that aren't owners

Nothing is changed. Team members and maintainers are expected with the member
role, so list owners in `admins` even when they're in a team:

```hcl
detect_unmanaged_access = true
known_members = {
  admins  = ["founder"]   # organization owners
  members = ["auditor"]   # members in no team
}
```

> [!NOTE]
> The member check reads every member's email through the provider, so it
> needs a token with the `read:user` or `user:email` scope. A GitHub App token
> can't do it: set `detect_unmanaged_members = false` (or leave
> `known_members` unset) and only the team checks run.

Outside collaborators aren't members. The
[repository](../repository/README.md#unmanaged-access) module checks them, and
teams, on each repository.

## Organization membership

With `manage_members = true`, the module manages who is in the organization and
in which role (`github_membership`):

- `known_members.admins` are owners
- `known_members.members`, and every team member and maintainer who isn't in
  `admins`, are members

Removing someone from all of these removes them from the organization, along
with their forks of its private repositories. Moving someone out of `admins`
demotes them to member. Adding someone who isn't in the organization sends
them an invitation. Members nobody declares are left alone: turn on
`detect_unmanaged_access` to have plans report them.

Two guards fail the plan:

- `manage_members` without `known_members`, which would make every owner a
  member
- fewer owners in `known_members.admins` than `min_admins` (default `1`). Set
  `min_admins = 2` so that one change can't leave a single owner.

Adopt existing members with `import` blocks before turning it on, so that the
first plan shows imports rather than invitations. The import ID is
`<org>:<login>`, and the key is the lower-case login:

```hcl
import {
  for_each = toset(["founder", "auditor"])
  to       = module.organization.github_membership.this[each.key]
  id       = "my-org:${each.key}"
}

module "organization" {
  # ...
  manage_members = true
  min_admins     = 2
  known_members = {
    admins  = ["founder", "cofounder"]
    members = ["auditor"]
  }
}
```

The token needs the `admin:org` scope, or a GitHub App with Members: write.
A GitHub App token can't run the member check of `detect_unmanaged_access`, so
when one plans or applies, keep `known_members` set and turn off only that
check with `detect_unmanaged_members = false`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.8.0 |
| github | ~> 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| github | ~> 6.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [github_membership.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/membership) | resource |
| [github_organization_ruleset.rulesets](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/organization_ruleset) | resource |
| [github_organization_settings.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/organization_settings) | resource |
| [github_team.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/team) | resource |
| [github_team_membership.this](https://registry.terraform.io/providers/integrations/github/latest/docs/resources/team_membership) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| org\_name | The name of the organization | `string` | n/a | yes |
| detect\_unmanaged\_access | Warn at plan about access granted outside this module, such as by hand:<br/>teams that teams doesn't declare, and team members it doesn't list. With<br/>known\_members, also organization members and owners it doesn't declare.<br/>Nothing is changed. | `bool` | `false` | no |
| detect\_unmanaged\_members | With detect\_unmanaged\_access and known\_members, also compare the<br/>organization's members and owners with known\_members. That reads every<br/>member's email, which needs a token with the read:user or user:email scope:<br/>set false when planning with a GitHub App token. Teams and team members are<br/>still checked, and manage\_members still works. | `bool` | `true` | no |
| known\_members | Organization members, by role. admins are the organization's owners.<br/>members are the members in no team: team members and maintainers are<br/>expected already, with the member role. detect\_unmanaged\_access compares<br/>them with the organization (see detect\_unmanaged\_members); null skips that<br/>check. With manage\_members they're also managed. | <pre>object({<br/>    admins  = optional(list(string), [])<br/>    members = optional(list(string), [])<br/>  })</pre> | `null` | no |
| manage\_members | Manage organization membership: known\_members.admins become owners, and<br/>known\_members.members and every team member and maintainer become members.<br/>Removing someone from all of them removes them from the organization.<br/>Needs known\_members. Members nobody declares are left alone. Adopt existing<br/>members with import blocks (ID "<org>:<login>") before turning it on. | `bool` | `false` | no |
| min\_admins | With manage\_members, the fewest owners known\_members.admins may list. Plans fail below it, so that one change can't remove every owner. | `number` | `1` | no |
| rulesets | Organization rulesets, keyed by ruleset name. They need GitHub Team or<br/>above. The rules object is the same as the repository module's. Target<br/>repositories with repository\_name (default: all repositories) or<br/>repository\_id, not both. include defaults to the default branch for branch<br/>rulesets and to all tags for tag rulesets. | <pre>map(object({<br/>    target      = optional(string, "branch")<br/>    enforcement = optional(string, "active")<br/>    include     = optional(list(string))<br/>    exclude     = optional(list(string), [])<br/>    repository_name = optional(object({<br/>      include   = optional(list(string), ["~ALL"])<br/>      exclude   = optional(list(string), [])<br/>      protected = optional(bool, false)<br/>    }))<br/>    repository_id = optional(list(number))<br/>    bypass_actors = optional(list(object({<br/>      actor_type  = string<br/>      actor_id    = optional(number)<br/>      bypass_mode = optional(string, "always")<br/>    })), [])<br/>    # BEGIN shared-rules-type<br/>    rules = optional(object({<br/>      creation                = optional(bool)<br/>      update                  = optional(bool)<br/>      deletion                = optional(bool, true)<br/>      non_fast_forward        = optional(bool, true)<br/>      required_linear_history = optional(bool)<br/>      required_signatures     = optional(bool)<br/>      pull_request = optional(object({<br/>        required_approving_review_count   = optional(number, 1)<br/>        dismiss_stale_reviews_on_push     = optional(bool, true)<br/>        require_code_owner_review         = optional(bool, false)<br/>        require_last_push_approval        = optional(bool, false)<br/>        required_review_thread_resolution = optional(bool, true)<br/>        allowed_merge_methods             = optional(list(string))<br/>      }))<br/>      required_status_checks = optional(object({<br/>        strict                   = optional(bool, false)<br/>        do_not_enforce_on_create = optional(bool, false)<br/>        checks = list(object({<br/>          context        = string<br/>          integration_id = optional(number)<br/>        }))<br/>      }))<br/>    }), {})<br/>    # END shared-rules-type<br/>  }))</pre> | `{}` | no |
| settings | Organization settings | <pre>object({<br/>    billing_email                                                = optional(string)<br/>    company                                                      = optional(string)<br/>    blog                                                         = optional(string)<br/>    email                                                        = optional(string)<br/>    twitter_username                                             = optional(string)<br/>    location                                                     = optional(string)<br/>    name                                                         = optional(string)<br/>    description                                                  = optional(string)<br/>    has_organization_projects                                    = optional(bool)<br/>    has_repository_projects                                      = optional(bool)<br/>    default_repository_permission                                = optional(string)<br/>    members_can_create_repositories                              = optional(bool)<br/>    members_can_create_public_repositories                       = optional(bool)<br/>    members_can_create_private_repositories                      = optional(bool)<br/>    members_can_create_internal_repositories                     = optional(bool)<br/>    members_can_create_pages                                     = optional(bool)<br/>    members_can_create_public_pages                              = optional(bool)<br/>    members_can_create_private_pages                             = optional(bool)<br/>    members_can_fork_private_repositories                        = optional(bool)<br/>    web_commit_signoff_required                                  = optional(bool)<br/>    advanced_security_enabled_for_new_repositories               = optional(bool)<br/>    dependabot_alerts_enabled_for_new_repositories               = optional(bool)<br/>    dependabot_security_updates_enabled_for_new_repositories     = optional(bool)<br/>    dependency_graph_enabled_for_new_repositories                = optional(bool)<br/>    secret_scanning_enabled_for_new_repositories                 = optional(bool)<br/>    secret_scanning_push_protection_enabled_for_new_repositories = optional(bool)<br/><br/>  })</pre> | `{}` | no |
| teams | A map of teams and their members. members get the member role and maintainers the maintainer role; a user can't be in both. | <pre>map(object({<br/>    description          = optional(string, "A description of the team")<br/>    members              = optional(list(string), [])<br/>    maintainers          = optional(list(string), [])<br/>    privacy              = optional(string)<br/>    notification_setting = optional(string)<br/>    parent_team_id       = optional(string)<br/>    ldap_dn              = optional(string)<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| ruleset\_ids | Map of organization ruleset name (from var.rulesets) to GitHub ruleset ID |
| team\_ids | Map of team key to GitHub team ID |
<!-- END_TF_DOCS -->
