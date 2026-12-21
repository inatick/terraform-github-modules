# Looked up so that plans fail early if org_name does not exist.
# tflint-ignore: terraform_unused_declarations
data "github_organization" "this" {
  name = var.org_name
  # Only the organization's existence is checked. Without summary_only the
  # provider also reads every member's email, which needs the user:email or
  # read:user scope and fails with a GitHub App token.
  summary_only = true
}

resource "github_organization_settings" "this" {
  billing_email                                                = var.settings.billing_email
  company                                                      = var.settings.company
  blog                                                         = var.settings.blog
  email                                                        = var.settings.email
  twitter_username                                             = var.settings.twitter_username
  location                                                     = var.settings.location
  name                                                         = var.settings.name
  description                                                  = var.settings.description
  has_organization_projects                                    = var.settings.has_organization_projects
  has_repository_projects                                      = var.settings.has_repository_projects
  default_repository_permission                                = var.settings.default_repository_permission
  members_can_create_repositories                              = var.settings.members_can_create_repositories
  members_can_create_public_repositories                       = var.settings.members_can_create_public_repositories
  members_can_create_private_repositories                      = var.settings.members_can_create_private_repositories
  members_can_create_internal_repositories                     = var.settings.members_can_create_internal_repositories
  members_can_create_pages                                     = var.settings.members_can_create_pages
  members_can_create_public_pages                              = var.settings.members_can_create_public_pages
  members_can_create_private_pages                             = var.settings.members_can_create_private_pages
  members_can_fork_private_repositories                        = var.settings.members_can_fork_private_repositories
  web_commit_signoff_required                                  = var.settings.web_commit_signoff_required
  advanced_security_enabled_for_new_repositories               = var.settings.advanced_security_enabled_for_new_repositories
  dependabot_alerts_enabled_for_new_repositories               = var.settings.dependabot_alerts_enabled_for_new_repositories
  dependabot_security_updates_enabled_for_new_repositories     = var.settings.dependabot_security_updates_enabled_for_new_repositories
  dependency_graph_enabled_for_new_repositories                = var.settings.dependency_graph_enabled_for_new_repositories
  secret_scanning_enabled_for_new_repositories                 = var.settings.secret_scanning_enabled_for_new_repositories
  secret_scanning_push_protection_enabled_for_new_repositories = var.settings.secret_scanning_push_protection_enabled_for_new_repositories
}

resource "github_team" "this" {
  for_each             = var.teams
  name                 = each.key
  description          = each.value.description
  privacy              = each.value.privacy
  notification_setting = each.value.notification_setting
  parent_team_id       = each.value.parent_team_id
  ldap_dn              = each.value.ldap_dn
}

# Organization membership, when manage_members is set: every owner in
# known_members.admins, every member in known_members.members, and every team
# member and maintainer. Owners get the admin role and everyone else the member
# role. Removing someone from all of these removes them from the organization;
# moving them from admins to members or a team demotes them. Members nobody
# declares are left alone (detect_unmanaged_access reports them). Adding someone
# who isn't in the organization sends them an invitation.
resource "github_membership" "this" {
  for_each = local.managed_members

  username = each.value.username
  role     = each.value.role

  lifecycle {
    precondition {
      condition     = var.known_members != null
      error_message = "manage_members needs known_members: without it every owner would become a member. Set known_members.admins to the organization's owners."
    }
    precondition {
      condition     = length(local.known_admins) >= var.min_admins
      error_message = "known_members.admins lists ${length(local.known_admins)} owner(s), fewer than min_admins (${var.min_admins}). Removing owners below that could lock everyone out of the organization."
    }
  }
}

resource "github_team_membership" "this" {
  for_each = {
    for pair in flatten([
      for team_key, team_val in var.teams : concat(
        [for member in team_val.members : { team = team_key, member = member, role = "member" }],
        [for member in team_val.maintainers : { team = team_key, member = member, role = "maintainer" }],
      )
    ]) : "${pair.team}-${pair.member}" => pair
  }

  team_id  = github_team.this[each.value.team].id
  username = each.value.member
  role     = each.value.role

  # With manage_members, someone joins the organization before their teams and
  # leaves their teams before the organization.
  depends_on = [github_membership.this]
}

# Access granted outside this module, such as by hand on GitHub. Read only when
# detect_unmanaged_access is set. The checks below warn at plan and change
# nothing. Changes to declared memberships, such as a role, already show as
# drift.
data "github_organization_teams" "all" {
  count = var.detect_unmanaged_access ? 1 : 0

  summary_only = true
}

# Members of child teams are left out: they belong to the child team.
data "github_team" "managed" {
  for_each = var.detect_unmanaged_access ? var.teams : {}

  slug            = github_team.this[each.key].slug
  membership_type = "immediate"
}

# Without summary_only the provider reads every member's email, so this needs a
# token with the read:user or user:email scope. A GitHub App token can't.
data "github_organization" "members" {
  count = var.detect_unmanaged_access && var.detect_unmanaged_members && var.known_members != null ? 1 : 0

  name         = var.org_name
  summary_only = false
}

locals {
  # GitHub logins and team names are case-insensitive.
  team_names = [for name in keys(var.teams) : lower(name)]
  team_users = { for name, t in var.teams : name => [for u in concat(t.members, t.maintainers) : lower(u)] }

  known_admins = var.known_members == null ? [] : distinct([for u in var.known_members.admins : lower(u)])
  known_users = distinct(concat(
    local.known_admins,
    var.known_members == null ? [] : [for u in var.known_members.members : lower(u)],
    flatten(values(local.team_users)),
  ))

  # lower(login) => { username, role } for manage_members. A login listed more
  # than once, in any case, is managed once, with the case it's first listed in.
  member_logins = var.known_members == null ? flatten([for t in values(var.teams) : concat(t.maintainers, t.members)]) : concat(
    var.known_members.admins,
    var.known_members.members,
    flatten([for t in values(var.teams) : concat(t.maintainers, t.members)]),
  )
  managed_members = var.manage_members ? {
    for login in distinct([for u in local.member_logins : lower(u)]) : login => {
      username = [for u in local.member_logins : u if lower(u) == login][0]
      role     = contains(local.known_admins, login) ? "admin" : "member"
    }
  } : {}

  unmanaged_teams = var.detect_unmanaged_access ? sort([
    for t in data.github_organization_teams.all[0].teams : t.name
    if !contains(local.team_names, lower(t.name))
  ]) : []

  unmanaged_team_members = sort(flatten([
    for name, team in data.github_team.managed : [
      for login in team.members : "${login} (${name})"
      if !contains(local.team_users[name], lower(login))
    ]
  ]))

  org_users = length(data.github_organization.members) == 0 ? [] : data.github_organization.members[0].users

  unmanaged_members = sort([
    for u in local.org_users : "${u.login} (${upper(u.role) == "ADMIN" ? "owner" : "member"})"
    if !contains(local.known_users, lower(u.login))
  ])

  # Known members whose role isn't the one known_members gives them.
  changed_roles = sort([
    for u in local.org_users : "${u.login} (${upper(u.role) == "ADMIN" ? "owner" : "member"})"
    if contains(local.known_users, lower(u.login)) && (upper(u.role) == "ADMIN") != contains(local.known_admins, lower(u.login))
  ])
}

check "unmanaged_teams" {
  assert {
    condition     = length(local.unmanaged_teams) == 0
    error_message = "The organization has teams that teams doesn't declare: ${join(", ", local.unmanaged_teams)}. Declare them, or delete them on GitHub."
  }
}

check "unmanaged_team_members" {
  assert {
    condition     = length(local.unmanaged_team_members) == 0
    error_message = "Teams have members that teams doesn't declare: ${join(", ", local.unmanaged_team_members)}. Declare them, or remove them from the team on GitHub."
  }
}

check "unmanaged_members" {
  assert {
    condition     = length(local.unmanaged_members) == 0
    error_message = "The organization has members that neither teams nor known_members declares: ${join(", ", local.unmanaged_members)}. Declare them, or remove them from the organization on GitHub."
  }
}

check "changed_member_roles" {
  assert {
    condition     = length(local.changed_roles) == 0
    error_message = "Organization members have a role known_members doesn't give them: ${join(", ", local.changed_roles)}. Owners belong in known_members.admins, and no one else does. Fix known_members, or change the role on GitHub."
  }
}

resource "github_organization_ruleset" "rulesets" {
  for_each = var.rulesets

  name        = each.key
  target      = each.value.target
  enforcement = each.value.enforcement

  conditions {
    ref_name {
      include = coalesce(each.value.include, each.value.target == "tag" ? ["~ALL"] : ["~DEFAULT_BRANCH"])
      exclude = each.value.exclude
    }

    dynamic "repository_name" {
      # Default to every repository unless repository_id is set.
      for_each = each.value.repository_id != null ? [] : [coalesce(each.value.repository_name, { include = ["~ALL"], exclude = [], protected = false })]
      content {
        include   = repository_name.value.include
        exclude   = repository_name.value.exclude
        protected = repository_name.value.protected
      }
    }

    repository_id = each.value.repository_id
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
