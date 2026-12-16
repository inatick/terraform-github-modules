variable "owner" {
  type        = string
  description = "The organization that owns the repositories. Its GitHub plan is looked up to check that rulesets are supported."
}

variable "default_profiles" {
  type        = list(string)
  default     = []
  nullable    = false
  description = "Profiles applied to every repository, in order, before the repository's own profiles."
}

variable "profiles" {
  description = "Named, reusable repository configuration. Each profile can set repository settings, rulesets, team access, collaborators, app installations, labels, milestones and environments."
  nullable    = false
  default     = {}
  type = map(object({
    # BEGIN settings-type: one attribute per repository/ input, except
    # repository_name, description, rulesets, teams, team_ids, labels,
    # milestones, environments and app_installations
    # (scripts/check-type-drift.py).
    settings = optional(object({
      archived                         = optional(bool)
      is_private                       = optional(bool)
      allow_squash_merge               = optional(bool)
      allow_merge_commit               = optional(bool)
      allow_rebase_merge               = optional(bool)
      allow_auto_merge                 = optional(bool)
      allow_update_branch              = optional(bool)
      delete_branch_on_merge           = optional(bool)
      archive_on_destroy               = optional(bool)
      has_issues                       = optional(bool)
      has_discussions                  = optional(bool)
      has_projects                     = optional(bool)
      has_wiki                         = optional(bool)
      is_template                      = optional(bool)
      gitignore_template               = optional(string)
      license_template                 = optional(string)
      merge_commit_title               = optional(string)
      merge_commit_message             = optional(string)
      squash_merge_commit_title        = optional(string)
      squash_merge_commit_message      = optional(string)
      vulnerability_alerts             = optional(bool)
      dependabot_security_updates      = optional(bool)
      secret_scanning                  = optional(bool)
      secret_scanning_push_protection  = optional(bool)
      topics                           = optional(set(string))
      actions_enabled                  = optional(bool)
      allowed_actions                  = optional(string)
      github_owned_actions_allowed     = optional(bool)
      verified_actions_allowed         = optional(bool)
      action_patterns_allowed          = optional(set(string))
      sha_pinning_required             = optional(bool)
      default_workflow_permissions     = optional(string)
      can_approve_pull_request_reviews = optional(bool)
      detect_unmanaged_access          = optional(bool)
    }), {})
    # END settings-type
    # BEGIN shared-ruleset-type
    rulesets = optional(map(object({
      target      = optional(string, "branch")
      enforcement = optional(string, "active")
      include     = optional(list(string))
      exclude     = optional(list(string), [])
      bypass_actors = optional(list(object({
        actor_type  = string
        actor_id    = optional(number)
        bypass_mode = optional(string, "always")
      })), [])
      # BEGIN shared-rules-type
      rules = optional(object({
        creation                = optional(bool)
        update                  = optional(bool)
        deletion                = optional(bool, true)
        non_fast_forward        = optional(bool, true)
        required_linear_history = optional(bool)
        required_signatures     = optional(bool)
        pull_request = optional(object({
          required_approving_review_count   = optional(number, 1)
          dismiss_stale_reviews_on_push     = optional(bool, true)
          require_code_owner_review         = optional(bool, false)
          require_last_push_approval        = optional(bool, false)
          required_review_thread_resolution = optional(bool, true)
          allowed_merge_methods             = optional(list(string))
        }))
        required_status_checks = optional(object({
          strict                   = optional(bool, false)
          do_not_enforce_on_create = optional(bool, false)
          checks = list(object({
            context        = string
            integration_id = optional(number)
          }))
        }))
      }), {})
      # END shared-rules-type
    })), {})
    # END shared-ruleset-type
    # Team slug (or key of team_ids) to permission.
    teams = optional(map(string), {})
    # GitHub username to permission.
    collaborators = optional(map(string), {})
    # Name of your choosing to GitHub App installation ID.
    app_installations = optional(map(string), {})
    # BEGIN shared-label-type
    labels = optional(map(object({
      color       = string
      description = optional(string, "")
    })), {})
    # END shared-label-type
    # BEGIN shared-milestone-type
    milestones = optional(map(object({
      description = optional(string, "")
      due_date    = optional(string)
      state       = optional(string, "open")
    })), {})
    # END shared-milestone-type
    # BEGIN shared-environment-type
    environments = optional(map(object({
      wait_timer          = optional(number, 0)
      can_admins_bypass   = optional(bool, true)
      prevent_self_review = optional(bool, false)
      reviewers = optional(object({
        teams = optional(set(string), [])
        users = optional(set(number), [])
      }), {})
      branch_patterns = optional(set(string), [])
      tag_patterns    = optional(set(string), [])
    })), {})
    # END shared-environment-type
  }))
}

variable "repositories" {
  description = <<-EOT
    Repositories to manage, keyed by repository name. Each one inherits
    default_profiles, then its own profiles (later profiles win), then its own
    settings, rulesets, teams, collaborators, app installations, labels,
    milestones and environments. Set a ruleset, team, collaborator, app
    installation, label, milestone or environment to null to remove an
    inherited one. Deploy keys are set per repository, not in profiles.
  EOT
  nullable    = false
  type = map(object({
    description = optional(string)
    profiles    = optional(list(string), [])
    # BEGIN settings-type
    settings = optional(object({
      archived                         = optional(bool)
      is_private                       = optional(bool)
      allow_squash_merge               = optional(bool)
      allow_merge_commit               = optional(bool)
      allow_rebase_merge               = optional(bool)
      allow_auto_merge                 = optional(bool)
      allow_update_branch              = optional(bool)
      delete_branch_on_merge           = optional(bool)
      archive_on_destroy               = optional(bool)
      has_issues                       = optional(bool)
      has_discussions                  = optional(bool)
      has_projects                     = optional(bool)
      has_wiki                         = optional(bool)
      is_template                      = optional(bool)
      gitignore_template               = optional(string)
      license_template                 = optional(string)
      merge_commit_title               = optional(string)
      merge_commit_message             = optional(string)
      squash_merge_commit_title        = optional(string)
      squash_merge_commit_message      = optional(string)
      vulnerability_alerts             = optional(bool)
      dependabot_security_updates      = optional(bool)
      secret_scanning                  = optional(bool)
      secret_scanning_push_protection  = optional(bool)
      topics                           = optional(set(string))
      actions_enabled                  = optional(bool)
      allowed_actions                  = optional(string)
      github_owned_actions_allowed     = optional(bool)
      verified_actions_allowed         = optional(bool)
      action_patterns_allowed          = optional(set(string))
      sha_pinning_required             = optional(bool)
      default_workflow_permissions     = optional(string)
      can_approve_pull_request_reviews = optional(bool)
      detect_unmanaged_access          = optional(bool)
    }), {})
    # END settings-type
    # BEGIN shared-ruleset-type
    rulesets = optional(map(object({
      target      = optional(string, "branch")
      enforcement = optional(string, "active")
      include     = optional(list(string))
      exclude     = optional(list(string), [])
      bypass_actors = optional(list(object({
        actor_type  = string
        actor_id    = optional(number)
        bypass_mode = optional(string, "always")
      })), [])
      # BEGIN shared-rules-type
      rules = optional(object({
        creation                = optional(bool)
        update                  = optional(bool)
        deletion                = optional(bool, true)
        non_fast_forward        = optional(bool, true)
        required_linear_history = optional(bool)
        required_signatures     = optional(bool)
        pull_request = optional(object({
          required_approving_review_count   = optional(number, 1)
          dismiss_stale_reviews_on_push     = optional(bool, true)
          require_code_owner_review         = optional(bool, false)
          require_last_push_approval        = optional(bool, false)
          required_review_thread_resolution = optional(bool, true)
          allowed_merge_methods             = optional(list(string))
        }))
        required_status_checks = optional(object({
          strict                   = optional(bool, false)
          do_not_enforce_on_create = optional(bool, false)
          checks = list(object({
            context        = string
            integration_id = optional(number)
          }))
        }))
      }), {})
      # END shared-rules-type
    })), {})
    # END shared-ruleset-type
    # Team slug (or key of team_ids) to permission.
    teams = optional(map(string), {})
    # GitHub username to permission.
    collaborators = optional(map(string), {})
    # Name of your choosing to GitHub App installation ID.
    app_installations = optional(map(string), {})
    # Title to deploy key. Per repository only: GitHub doesn't allow a
    # public key on more than one repository, so profiles can't set these.
    deploy_keys = optional(map(object({
      key       = string
      read_only = optional(bool, true)
    })), {})
    # BEGIN shared-label-type
    labels = optional(map(object({
      color       = string
      description = optional(string, "")
    })), {})
    # END shared-label-type
    # BEGIN shared-milestone-type
    milestones = optional(map(object({
      description = optional(string, "")
      due_date    = optional(string)
      state       = optional(string, "open")
    })), {})
    # END shared-milestone-type
    # BEGIN shared-environment-type
    environments = optional(map(object({
      wait_timer          = optional(number, 0)
      can_admins_bypass   = optional(bool, true)
      prevent_self_review = optional(bool, false)
      reviewers = optional(object({
        teams = optional(set(string), [])
        users = optional(set(number), [])
      }), {})
      branch_patterns = optional(set(string), [])
      tag_patterns    = optional(set(string), [])
    })), {})
    # END shared-environment-type
  }))
}

variable "team_ids" {
  type        = map(string)
  default     = {}
  nullable    = false
  description = "Team IDs by key, normally the organization module's team_ids output. Keys of teams found here use that ID, which also makes Terraform create the team first. Other keys are used as team slugs."
}

variable "on_unsupported_rulesets" {
  type        = string
  default     = "fail"
  nullable    = false
  description = <<-EOT
    What to do when the organization is on the GitHub Free plan and a private
    repository has rulesets, which GitHub rejects on Free. "fail" (default)
    fails the plan and names the repositories. "skip" drops those rulesets.
  EOT

  validation {
    condition     = contains(["fail", "skip"], var.on_unsupported_rulesets)
    error_message = "on_unsupported_rulesets must be \"fail\" or \"skip\"."
  }
}
