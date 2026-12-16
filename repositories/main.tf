locals {
  # Profile names each repository uses, in the order they are applied.
  profile_names = {
    for name, repo in var.repositories : name => concat(var.default_profiles, repo.profiles)
  }

  unknown_profiles = sort(distinct(flatten([
    for names in values(local.profile_names) : [for p in names : p if !contains(keys(var.profiles), p)]
  ])))

  # Merge the layers in order: default profiles, the repository's profiles,
  # then the repository's own settings, rulesets, teams, collaborators, app
  # installations, labels, milestones and environments. Later layers win.
  #
  # Settings are merged key by key. Unset (null) attributes are dropped from
  # each layer first, so a layer that leaves a setting unset doesn't reset a
  # value an earlier layer set. Rulesets are merged by name: a later ruleset
  # with the same name replaces the earlier one as a whole, and null removes it.
  # Teams, collaborators, app installations, labels, milestones and
  # environments are merged by key in the same way.
  resolved = {
    for name, repo in var.repositories : name => {
      description = repo.description
      profiles    = local.profile_names[name]
      settings = merge([
        for layer in concat(
          [for p in local.profile_names[name] : var.profiles[p].settings if contains(keys(var.profiles), p)],
          [repo.settings],
        ) : { for k, v in layer : k => v if v != null }
      ]...)
      rulesets = {
        for k, v in merge(concat(
          [for p in local.profile_names[name] : var.profiles[p].rulesets if contains(keys(var.profiles), p)],
          [repo.rulesets],
        )...) : k => v if v != null
      }
      teams = {
        for k, v in merge(concat(
          [for p in local.profile_names[name] : var.profiles[p].teams if contains(keys(var.profiles), p)],
          [repo.teams],
        )...) : k => v if v != null
      }
      collaborators = {
        for k, v in merge(concat(
          [for p in local.profile_names[name] : var.profiles[p].collaborators if contains(keys(var.profiles), p)],
          [repo.collaborators],
        )...) : k => v if v != null
      }
      app_installations = {
        for k, v in merge(concat(
          [for p in local.profile_names[name] : var.profiles[p].app_installations if contains(keys(var.profiles), p)],
          [repo.app_installations],
        )...) : k => v if v != null
      }
      labels = {
        for k, v in merge(concat(
          [for p in local.profile_names[name] : var.profiles[p].labels if contains(keys(var.profiles), p)],
          [repo.labels],
        )...) : k => v if v != null
      }
      milestones = {
        for k, v in merge(concat(
          [for p in local.profile_names[name] : var.profiles[p].milestones if contains(keys(var.profiles), p)],
          [repo.milestones],
        )...) : k => v if v != null
      }
      environments = {
        for k, v in merge(concat(
          [for p in local.profile_names[name] : var.profiles[p].environments if contains(keys(var.profiles), p)],
          [repo.environments],
        )...) : k => v if v != null
      }
      # Not in profiles: GitHub doesn't allow a public key on two repositories.
      deploy_keys = { for k, v in repo.deploy_keys : k => v if v != null }
    }
  }

  # Repositories whose rulesets GitHub Free rejects. Unset is_private means
  # private, the repository module's default.
  private_with_rulesets = sort([
    for name, r in local.resolved : name
    if length(r.rulesets) > 0 && try(r.settings.is_private, true)
  ])

  # Private repositories that turn on secret scanning or push protection, which
  # GitHub Free rejects, and those that only turn them off.
  private_with_secret_scanning = sort([
    for name, r in local.resolved : name
    if try(r.settings.is_private, true) && anytrue([
      try(r.settings.secret_scanning, false),
      try(r.settings.secret_scanning_push_protection, false),
    ])
  ])
  drop_secret_scanning = local.on_free_plan ? [
    for name, r in local.resolved : name
    if try(r.settings.is_private, true) && !contains(local.private_with_secret_scanning, name)
  ] : []

  # Private repositories with environments, which GitHub Free rejects, and those
  # whose environments have rules that GitHub Team rejects or, worse, that the
  # provider drops without an error.
  private_with_environments = sort([
    for name, r in local.resolved : name
    if length(r.environments) > 0 && try(r.settings.is_private, true)
  ])
  private_with_environment_rules = sort([
    for name, r in local.resolved : name
    if try(r.settings.is_private, true) && anytrue([
      for e in values(r.environments) : anytrue([
        e.wait_timer > 0,
        !e.can_admins_bypass,
        e.prevent_self_review,
        length(e.reviewers.teams) + length(e.reviewers.users) > 0,
      ])
    ])
  ])

  # Every app installation ID used, so that they're looked up only when needed.
  app_installation_ids = sort(distinct(flatten([for r in values(local.resolved) : values(r.app_installations)])))

  # Repositories that share a deploy key, which GitHub rejects. Keys are
  # compared by type and key, ignoring the comment. A key repeated within one
  # repository is caught by the repository module.
  deploy_key_repositories = {
    for pair in flatten([
      for name, r in local.resolved : [
        for k in values(r.deploy_keys) : { key = try(regex("^\\S+\\s+\\S+", trimspace(k.key)), k.key), repository = name }
      ]
    ]) : pair.key => pair.repository...
  }
  shared_deploy_keys = sort([
    for repos in values(local.deploy_key_repositories) : join(", ", sort(distinct(repos))) if length(distinct(repos)) > 1
  ])

  on_free_plan  = lower(data.github_organization.this.plan) == "free"
  skip_rulesets = local.on_free_plan && var.on_unsupported_rulesets == "skip" ? local.private_with_rulesets : []
}

data "github_organization" "this" {
  name         = var.owner
  summary_only = true

  lifecycle {
    precondition {
      condition     = length(local.unknown_profiles) == 0
      error_message = "Unknown profile(s): ${join(", ", local.unknown_profiles)}. Every name in default_profiles and repositories[*].profiles must be a key of var.profiles."
    }

    precondition {
      condition     = length(local.shared_deploy_keys) == 0
      error_message = "GitHub doesn't allow a deploy key on more than one repository. These repositories share a key: ${join("; ", local.shared_deploy_keys)}. Use a separate key for each."
    }

    postcondition {
      condition     = lower(self.plan) != "free" || var.on_unsupported_rulesets == "skip" || length(local.private_with_rulesets) == 0
      error_message = "The ${var.owner} organization is on the GitHub Free plan, and rulesets require GitHub Team for private repositories: ${join(", ", local.private_with_rulesets)}. Make each repository public, remove its rulesets, set on_unsupported_rulesets = \"skip\", or upgrade the plan."
    }

    postcondition {
      condition     = lower(self.plan) != "free" || length(local.private_with_secret_scanning) == 0
      error_message = "The ${var.owner} organization is on the GitHub Free plan, where secret scanning only works on public repositories. Set secret_scanning and secret_scanning_push_protection to false for: ${join(", ", local.private_with_secret_scanning)}. Or make the repository public, or upgrade the plan."
    }

    postcondition {
      condition     = lower(self.plan) != "free" || length(local.private_with_environments) == 0
      error_message = "The ${var.owner} organization is on the GitHub Free plan, where environments only work on public repositories: ${join(", ", local.private_with_environments)}. Make each repository public, remove its environments, or upgrade the plan."
    }

    postcondition {
      condition     = lower(self.plan) != "team" || length(local.private_with_environment_rules) == 0
      error_message = "The ${var.owner} organization is on the GitHub Team plan, where environments of private repositories can only limit branches and tags. Remove wait_timer, reviewers, prevent_self_review and can_admins_bypass = false from the environments of: ${join(", ", local.private_with_environment_rules)}. Or make the repository public, or upgrade to GitHub Enterprise."
    }
  }
}

# Checks at plan time that each app installation exists and is set to selected
# repositories: GitHub can't remove a repository from one set to all of them.
# Listing installations needs an organization owner, so it's only read when one
# is used.
# Only its postconditions use it, which tflint doesn't count.
# tflint-ignore: terraform_unused_declarations
data "github_organization_app_installations" "this" {
  count = length(local.app_installation_ids) > 0 ? 1 : 0

  lifecycle {
    postcondition {
      condition     = length(setsubtract(local.app_installation_ids, [for i in self.installations : tostring(i.id)])) == 0
      error_message = "These app installation IDs aren't installations in the ${var.owner} organization: ${join(", ", setsubtract(local.app_installation_ids, [for i in self.installations : tostring(i.id)]))}. Install the App first, and use the number at the end of the installation's settings URL."
    }

    postcondition {
      condition     = length([for i in self.installations : i.id if i.repository_selection == "all" && contains(local.app_installation_ids, tostring(i.id))]) == 0
      error_message = "These app installations are set to all repositories, so they can't be managed per repository: ${join(", ", [for i in self.installations : "${i.app_slug} (${i.id})" if i.repository_selection == "all" && contains(local.app_installation_ids, tostring(i.id))])}. Set them to \"Only select repositories\" on GitHub, or remove them from app_installations."
    }
  }
}

module "repository" {
  source   = "../repository"
  for_each = local.resolved

  repository_name        = each.key
  description            = each.value.description
  archived               = try(each.value.settings.archived, null)
  is_private             = try(each.value.settings.is_private, null)
  allow_squash_merge     = try(each.value.settings.allow_squash_merge, null)
  allow_merge_commit     = try(each.value.settings.allow_merge_commit, null)
  allow_rebase_merge     = try(each.value.settings.allow_rebase_merge, null)
  allow_auto_merge       = try(each.value.settings.allow_auto_merge, null)
  allow_update_branch    = try(each.value.settings.allow_update_branch, null)
  delete_branch_on_merge = try(each.value.settings.delete_branch_on_merge, null)
  archive_on_destroy     = try(each.value.settings.archive_on_destroy, null)
  has_issues             = try(each.value.settings.has_issues, null)
  has_discussions        = try(each.value.settings.has_discussions, null)
  has_projects           = try(each.value.settings.has_projects, null)
  has_wiki               = try(each.value.settings.has_wiki, null)
  is_template            = try(each.value.settings.is_template, null)
  gitignore_template     = try(each.value.settings.gitignore_template, null)
  license_template       = try(each.value.settings.license_template, null)

  merge_commit_title          = try(each.value.settings.merge_commit_title, null)
  merge_commit_message        = try(each.value.settings.merge_commit_message, null)
  squash_merge_commit_title   = try(each.value.settings.squash_merge_commit_title, null)
  squash_merge_commit_message = try(each.value.settings.squash_merge_commit_message, null)
  vulnerability_alerts        = try(each.value.settings.vulnerability_alerts, null)
  dependabot_security_updates = try(each.value.settings.dependabot_security_updates, null)

  # Already off, and not available, on private repositories on GitHub Free.
  secret_scanning                 = contains(local.drop_secret_scanning, each.key) ? null : try(each.value.settings.secret_scanning, null)
  secret_scanning_push_protection = contains(local.drop_secret_scanning, each.key) ? null : try(each.value.settings.secret_scanning_push_protection, null)

  topics = try(each.value.settings.topics, null)

  actions_enabled                  = try(each.value.settings.actions_enabled, null)
  allowed_actions                  = try(each.value.settings.allowed_actions, null)
  github_owned_actions_allowed     = try(each.value.settings.github_owned_actions_allowed, null)
  verified_actions_allowed         = try(each.value.settings.verified_actions_allowed, null)
  action_patterns_allowed          = try(each.value.settings.action_patterns_allowed, null)
  sha_pinning_required             = try(each.value.settings.sha_pinning_required, null)
  default_workflow_permissions     = try(each.value.settings.default_workflow_permissions, null)
  can_approve_pull_request_reviews = try(each.value.settings.can_approve_pull_request_reviews, null)
  detect_unmanaged_access          = try(each.value.settings.detect_unmanaged_access, null)

  rulesets = contains(local.skip_rulesets, each.key) ? {} : each.value.rulesets
  teams    = each.value.teams
  team_ids = var.team_ids
  labels   = each.value.labels

  collaborators     = each.value.collaborators
  app_installations = each.value.app_installations
  deploy_keys       = each.value.deploy_keys
  milestones        = each.value.milestones
  environments      = each.value.environments
}
