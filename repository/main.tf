resource "github_repository" "this" {
  name                   = var.repository_name
  description            = var.description
  archived               = var.archived
  visibility             = var.is_private ? "private" : "public"
  allow_squash_merge     = var.allow_squash_merge
  allow_merge_commit     = var.allow_merge_commit
  allow_rebase_merge     = var.allow_rebase_merge
  allow_auto_merge       = var.allow_auto_merge
  allow_update_branch    = var.allow_update_branch
  delete_branch_on_merge = var.delete_branch_on_merge
  archive_on_destroy     = var.archive_on_destroy
  has_issues             = var.has_issues
  has_discussions        = var.has_discussions
  has_projects           = var.has_projects
  has_wiki               = var.has_wiki
  is_template            = var.is_template
  gitignore_template     = var.gitignore_template
  license_template       = var.license_template

  merge_commit_title          = var.merge_commit_title
  merge_commit_message        = var.merge_commit_message
  squash_merge_commit_title   = var.squash_merge_commit_title
  squash_merge_commit_message = var.squash_merge_commit_message

  # null leaves the topics on GitHub as they are.
  topics = var.topics

  # The provider always reads both statuses, so both are set or neither is.
  # Without the block, GitHub's values are left as they are.
  dynamic "security_and_analysis" {
    for_each = local.manage_secret_scanning ? [1] : []
    content {
      secret_scanning {
        status = coalesce(var.secret_scanning, false) ? "enabled" : "disabled"
      }
      secret_scanning_push_protection {
        status = coalesce(var.secret_scanning_push_protection, false) ? "enabled" : "disabled"
      }
    }
  }

  lifecycle {
    # Defaulting the unset one to false could turn protection off.
    precondition {
      condition     = (var.secret_scanning == null) == (var.secret_scanning_push_protection == null)
      error_message = "Set both secret_scanning and secret_scanning_push_protection for ${var.repository_name}, or neither: the provider manages them together."
    }
  }
}

locals {
  manage_secret_scanning = var.secret_scanning != null || var.secret_scanning_push_protection != null
}

# The provider's vulnerability_alerts argument on github_repository is
# deprecated in favour of this resource. It exists only when the input is set:
# destroying it turns alerts off.
resource "github_repository_vulnerability_alerts" "this" {
  count = var.vulnerability_alerts == null ? 0 : 1

  repository = github_repository.this.name
  enabled    = var.vulnerability_alerts
}

# Destroying this resource turns security updates off.
resource "github_repository_dependabot_security_updates" "this" {
  count = var.dependabot_security_updates == null ? 0 : 1

  repository = github_repository.this.name
  enabled    = var.dependabot_security_updates

  # Security updates need alerts, so alerts are turned on first.
  depends_on = [github_repository_vulnerability_alerts.this]

  lifecycle {
    precondition {
      condition     = !(coalesce(var.dependabot_security_updates, false) && !coalesce(var.vulnerability_alerts, true))
      error_message = "dependabot_security_updates = true for ${var.repository_name} needs Dependabot alerts, but vulnerability_alerts is false."
    }
  }
}

locals {
  # A null value means "no ruleset" (the repositories module uses it to opt
  # out of an inherited ruleset).
  rulesets = { for name, r in var.rulesets : name => r if r != null }
}

resource "github_repository_ruleset" "this" {
  for_each = local.rulesets

  name        = each.key
  repository  = github_repository.this.name
  target      = each.value.target
  enforcement = each.value.enforcement

  conditions {
    ref_name {
      include = coalesce(each.value.include, each.value.target == "tag" ? ["~ALL"] : ["~DEFAULT_BRANCH"])
      exclude = each.value.exclude
    }
  }

  dynamic "bypass_actors" {
    for_each = each.value.bypass_actors
    content {
      actor_type  = bypass_actors.value.actor_type
      actor_id    = bypass_actors.value.actor_id
      bypass_mode = bypass_actors.value.bypass_mode
    }
  }

  rules {
    creation                = each.value.rules.creation
    update                  = each.value.rules.update
    deletion                = each.value.rules.deletion
    non_fast_forward        = each.value.rules.non_fast_forward
    required_linear_history = each.value.rules.required_linear_history
    required_signatures     = each.value.rules.required_signatures

    dynamic "pull_request" {
      for_each = each.value.rules.pull_request == null ? [] : [each.value.rules.pull_request]
      content {
        required_approving_review_count   = pull_request.value.required_approving_review_count
        dismiss_stale_reviews_on_push     = pull_request.value.dismiss_stale_reviews_on_push
        require_code_owner_review         = pull_request.value.require_code_owner_review
        require_last_push_approval        = pull_request.value.require_last_push_approval
        required_review_thread_resolution = pull_request.value.required_review_thread_resolution
        allowed_merge_methods             = pull_request.value.allowed_merge_methods
      }
    }

    dynamic "required_status_checks" {
      for_each = each.value.rules.required_status_checks == null ? [] : [each.value.rules.required_status_checks]
      content {
        strict_required_status_checks_policy = required_status_checks.value.strict
        do_not_enforce_on_create             = required_status_checks.value.do_not_enforce_on_create

        dynamic "required_check" {
          for_each = required_status_checks.value.checks
          content {
            context        = required_check.value.context
            integration_id = required_check.value.integration_id
          }
        }
      }
    }
  }
}

locals {
  # A null permission means "no access managed" (the repositories module uses it
  # to opt out of access inherited from a profile).
  teams = { for team, permission in var.teams : team => permission if permission != null }
}

resource "github_team_repository" "this" {
  for_each = local.teams

  # team_id takes an ID or a slug.
  team_id    = lookup(var.team_ids, each.key, each.key)
  repository = github_repository.this.name
  permission = each.value
}

locals {
  # As with teams, a null permission means "no access managed".
  collaborators = { for user, permission in var.collaborators : user => permission if permission != null }
}

resource "github_repository_collaborator" "this" {
  for_each = local.collaborators

  repository = github_repository.this.name
  username   = each.key
  permission = each.value
}

# Access granted outside this module, such as by hand on GitHub. Read only when
# detect_unmanaged_access is set. The checks below warn at plan and change
# nothing. Permission changes to declared access already show as drift.
data "github_collaborators" "direct" {
  count = var.detect_unmanaged_access ? 1 : 0

  owner       = split("/", github_repository.this.full_name)[0]
  repository  = github_repository.this.name
  affiliation = "direct"
}

data "github_repository_teams" "this" {
  count = var.detect_unmanaged_access ? 1 : 0

  full_name = github_repository.this.full_name
}

locals {
  # GitHub logins and team names are case-insensitive. A team is declared by
  # its slug or its name, the key of the organization module's team_ids.
  declared_collaborators = [for user in keys(local.collaborators) : lower(user)]
  declared_teams         = [for team in keys(local.teams) : lower(team)]

  unmanaged_collaborators = var.detect_unmanaged_access ? sort([
    for c in data.github_collaborators.direct[0].collaborator : "${c.login} (${c.permission})"
    if !contains(local.declared_collaborators, lower(c.login))
  ]) : []

  unmanaged_teams = var.detect_unmanaged_access ? sort([
    for t in data.github_repository_teams.this[0].teams : "${t.slug} (${t.permission})"
    if !contains(local.declared_teams, lower(t.slug)) && !contains(local.declared_teams, lower(t.name))
  ]) : []
}

check "unmanaged_collaborators" {
  assert {
    condition     = length(local.unmanaged_collaborators) == 0
    error_message = "${var.repository_name} has direct collaborators that collaborators doesn't declare: ${join(", ", local.unmanaged_collaborators)}. Declare them, or remove their access on GitHub."
  }
}

check "unmanaged_teams" {
  assert {
    condition     = length(local.unmanaged_teams) == 0
    error_message = "${var.repository_name} grants access to teams that teams doesn't declare: ${join(", ", local.unmanaged_teams)}. Declare them, or remove their access on GitHub."
  }
}

locals {
  # As with teams, a null installation ID means "not managed".
  app_installations = { for name, id in var.app_installations : name => id if id != null }
}

# Adds the repository to an App installation that is set to selected
# repositories. The provider reads the installation's repositories by name, so
# renaming the repository replaces this resource.
resource "github_app_installation_repository" "this" {
  for_each = local.app_installations

  installation_id = each.value
  repository      = github_repository.this.name
}

resource "github_repository_deploy_key" "this" {
  for_each = { for title, k in var.deploy_keys : title => k if k != null }

  repository = github_repository.this.name
  title      = each.key
  key        = each.value.key
  read_only  = each.value.read_only
}

locals {
  # The Actions policy is managed only when one of its inputs is set.
  manage_actions = anytrue([
    var.actions_enabled != null,
    var.allowed_actions != null,
    var.github_owned_actions_allowed != null,
    var.verified_actions_allowed != null,
    var.action_patterns_allowed != null,
    var.sha_pinning_required != null,
  ])
  actions_enabled = coalesce(var.actions_enabled, true)

  manage_workflow_permissions = var.default_workflow_permissions != null || var.can_approve_pull_request_reviews != null
}

# Destroying this resource resets the policy to enabled with all actions
# allowed.
resource "github_actions_repository_permissions" "this" {
  count = local.manage_actions ? 1 : 0

  repository = github_repository.this.name
  enabled    = local.actions_enabled

  # The provider doesn't send allowed_actions while Actions is disabled, so
  # setting it then would show a difference in every plan.
  allowed_actions      = local.actions_enabled ? var.allowed_actions : null
  sha_pinning_required = local.actions_enabled ? var.sha_pinning_required : null

  dynamic "allowed_actions_config" {
    for_each = local.actions_enabled && var.allowed_actions == "selected" ? [1] : []
    content {
      # false only stands in for null until the precondition below rejects it.
      github_owned_allowed = coalesce(var.github_owned_actions_allowed, false)
      verified_allowed     = coalesce(var.verified_actions_allowed, false)
      patterns_allowed     = var.action_patterns_allowed
    }
  }

  lifecycle {
    # The provider always sends allowed_actions, so there is no "leave as is".
    # Defaulting to "all" could loosen a stricter policy set on GitHub.
    precondition {
      condition     = !local.actions_enabled || var.allowed_actions != null
      error_message = "Set allowed_actions for ${var.repository_name}: managing its Actions policy replaces the whole policy, including which actions may run."
    }

    precondition {
      condition     = !local.actions_enabled || var.allowed_actions != "selected" || var.github_owned_actions_allowed != null
      error_message = "Set github_owned_actions_allowed for ${var.repository_name}: allowed_actions = \"selected\" needs it."
    }
  }
}

resource "github_workflow_repository_permissions" "this" {
  count = local.manage_workflow_permissions ? 1 : 0

  repository                       = github_repository.this.name
  default_workflow_permissions     = coalesce(var.default_workflow_permissions, "read")
  can_approve_pull_request_reviews = coalesce(var.can_approve_pull_request_reviews, false)
}

locals {
  # A null label is not managed (the repositories module uses it to opt out of a
  # label inherited from a profile).
  labels = { for name, l in var.labels : name => l if l != null }
}

# One resource per label. github_issue_labels would delete every label that
# isn't listed, including those that tools create.
resource "github_issue_label" "this" {
  for_each = local.labels

  repository  = github_repository.this.name
  name        = each.key
  color       = each.value.color
  description = each.value.description
}

locals {
  # As with labels, a null milestone is not managed.
  milestones = { for title, m in var.milestones : title => m if m != null }
}

resource "github_repository_milestone" "this" {
  for_each = local.milestones

  # The provider requires the owner here, unlike in its other repository
  # resources. full_name is "<owner>/<name>".
  owner       = split("/", github_repository.this.full_name)[0]
  repository  = github_repository.this.name
  title       = each.key
  description = each.value.description
  due_date    = each.value.due_date
  state       = each.value.state
}

locals {
  # As with labels, a null environment is not managed.
  environments = { for name, e in var.environments : name => e if e != null }

  # One entry per pattern. Git ref names can't contain ":", so keys are unique.
  deployment_policies = merge([
    for name, e in local.environments : merge(
      { for p in e.branch_patterns : "${name}:branch:${p}" => { environment = name, branch = p, tag = null } },
      { for p in e.tag_patterns : "${name}:tag:${p}" => { environment = name, branch = null, tag = p } },
    )
  ]...)
}

resource "github_repository_environment" "this" {
  for_each = local.environments

  repository          = github_repository.this.name
  environment         = each.key
  wait_timer          = each.value.wait_timer
  can_admins_bypass   = each.value.can_admins_bypass
  prevent_self_review = each.value.prevent_self_review

  dynamic "reviewers" {
    for_each = length(each.value.reviewers.teams) + length(each.value.reviewers.users) > 0 ? [each.value.reviewers] : []
    content {
      teams = [for t in reviewers.value.teams : tonumber(lookup(var.team_ids, t, t))]
      users = reviewers.value.users
    }
  }

  # protected_branches isn't offered: it only counts classic branch protection,
  # not rulesets, and lets every branch deploy if there is none.
  dynamic "deployment_branch_policy" {
    for_each = length(each.value.branch_patterns) + length(each.value.tag_patterns) > 0 ? [1] : []
    content {
      protected_branches     = false
      custom_branch_policies = true
    }
  }

  # Reviewers need read access to the repository first.
  depends_on = [github_team_repository.this, github_repository_collaborator.this]

  lifecycle {
    precondition {
      condition     = alltrue([for t in each.value.reviewers.teams : contains(keys(var.team_ids), t) || can(regex("^[0-9]+$", t))])
      error_message = "Each team reviewer of the ${each.key} environment of ${var.repository_name} must be a key of team_ids or a numeric team ID. The provider doesn't accept team slugs here."
    }
  }
}

resource "github_repository_environment_deployment_policy" "this" {
  for_each = local.deployment_policies

  repository     = github_repository.this.name
  environment    = github_repository_environment.this[each.value.environment].environment
  branch_pattern = each.value.branch
  tag_pattern    = each.value.tag
}
