variable "repository_name" {
  type        = string
  description = "The name of the repository"

  validation {
    condition     = length(var.repository_name) >= 1
    error_message = "The repository name must be at least 1 character long."
  }

  validation {
    # The characters GitHub accepts in a repository name. "." and ".." are reserved.
    condition     = can(regex("^[A-Za-z0-9._-]{1,100}$", var.repository_name)) && !contains([".", ".."], var.repository_name)
    error_message = "The repository name can only contain letters, digits, hyphens, underscores and dots, must be at most 100 characters, and can't be \".\" or \"..\"."
  }
}

variable "description" {
  type        = string
  default     = ""
  description = "Description of the repository"
  nullable    = false
}

variable "archived" {
  type        = bool
  default     = false
  description = "Whether the repository is archived"
  nullable    = false
}

variable "is_private" {
  type        = bool
  default     = true
  description = "Whether the repository is private"
  nullable    = false
}

variable "allow_squash_merge" {
  type        = bool
  default     = true
  description = "Whether squash merge is allowed"
  nullable    = false
}

variable "allow_merge_commit" {
  type        = bool
  default     = false
  description = "Whether merge commits are allowed"
  nullable    = false
}

variable "allow_rebase_merge" {
  type        = bool
  default     = false
  description = "Whether rebase merge is allowed"
  nullable    = false
}

variable "allow_auto_merge" {
  type        = bool
  default     = false
  description = "Whether pull requests can be set to merge automatically once requirements are met"
  nullable    = false
}

variable "allow_update_branch" {
  type        = bool
  default     = false
  description = "Whether to suggest updating pull request branches that are behind the base branch"
  nullable    = false
}

variable "delete_branch_on_merge" {
  type        = bool
  default     = false
  description = "Whether head branches are deleted automatically after pull requests are merged"
  nullable    = false
}

variable "archive_on_destroy" {
  type        = bool
  default     = true
  description = "Whether to archive the repository instead of deleting it on destroy"
  nullable    = false
}

variable "has_issues" {
  type        = bool
  default     = true
  description = "Whether issues are enabled"
  nullable    = false
}

variable "has_discussions" {
  type        = bool
  default     = true
  description = "Whether discussions are enabled"
  nullable    = false
}

variable "has_projects" {
  type        = bool
  default     = false
  description = "Whether projects are enabled"
  nullable    = false
}

variable "has_wiki" {
  type        = bool
  default     = false
  description = "Whether the wiki is enabled"
  nullable    = false
}

variable "is_template" {
  type        = bool
  default     = false
  description = "Whether the repository is a template"
  nullable    = false
}

variable "gitignore_template" {
  type        = string
  default     = ""
  description = "The gitignore template to use"
  nullable    = false
}

variable "license_template" {
  type        = string
  default     = ""
  description = "The license template to use"
  nullable    = false
}

variable "merge_commit_title" {
  type        = string
  default     = "MERGE_MESSAGE"
  description = "Title of merge commits: PR_TITLE or MERGE_MESSAGE. MERGE_MESSAGE needs merge_commit_message = \"PR_TITLE\". The default is GitHub's."
  nullable    = false

  validation {
    condition     = contains(["PR_TITLE", "MERGE_MESSAGE"], var.merge_commit_title)
    error_message = "merge_commit_title must be \"PR_TITLE\" or \"MERGE_MESSAGE\"."
  }
}

variable "merge_commit_message" {
  type        = string
  default     = "PR_TITLE"
  description = "Body of merge commits: PR_BODY, PR_TITLE or BLANK. The default is GitHub's."
  nullable    = false

  validation {
    condition     = contains(["PR_BODY", "PR_TITLE", "BLANK"], var.merge_commit_message)
    error_message = "merge_commit_message must be \"PR_BODY\", \"PR_TITLE\" or \"BLANK\"."
  }
}

variable "squash_merge_commit_title" {
  type        = string
  default     = "COMMIT_OR_PR_TITLE"
  description = "Title of squash merge commits: PR_TITLE or COMMIT_OR_PR_TITLE. COMMIT_OR_PR_TITLE needs squash_merge_commit_message = \"COMMIT_MESSAGES\". The default is GitHub's."
  nullable    = false

  validation {
    condition     = contains(["PR_TITLE", "COMMIT_OR_PR_TITLE"], var.squash_merge_commit_title)
    error_message = "squash_merge_commit_title must be \"PR_TITLE\" or \"COMMIT_OR_PR_TITLE\"."
  }
}

variable "squash_merge_commit_message" {
  type        = string
  default     = "COMMIT_MESSAGES"
  description = "Body of squash merge commits: PR_BODY, COMMIT_MESSAGES or BLANK. The default is GitHub's."
  nullable    = false

  validation {
    condition     = contains(["PR_BODY", "COMMIT_MESSAGES", "BLANK"], var.squash_merge_commit_message)
    error_message = "squash_merge_commit_message must be \"PR_BODY\", \"COMMIT_MESSAGES\" or \"BLANK\"."
  }
}

variable "vulnerability_alerts" {
  type        = bool
  default     = null
  description = "Whether Dependabot alerts are enabled. null (the default) leaves them as they are on GitHub. Changing a set value back to null turns alerts off, because the provider disables them when it stops managing them."
}

variable "dependabot_security_updates" {
  type        = bool
  default     = null
  description = "Whether Dependabot opens pull requests that fix vulnerable dependencies. Needs Dependabot alerts (vulnerability_alerts). null (the default) leaves it as it is on GitHub. Changing a set value back to null turns it off, because the provider disables it when it stops managing it."
}

variable "secret_scanning" {
  type        = bool
  default     = null
  description = "Whether secret scanning is enabled. Set it together with secret_scanning_push_protection, or leave both null (the default) to leave them as they are on GitHub. Private repositories need a paid GitHub plan and license."
}

variable "secret_scanning_push_protection" {
  type        = bool
  default     = null
  description = "Whether pushes that contain secrets are blocked. Set it together with secret_scanning."
}

variable "topics" {
  type        = set(string)
  default     = null
  description = "The repository's topics. null (the default) leaves them as they are on GitHub. When set, it replaces all topics."

  validation {
    condition     = var.topics == null || try(length(var.topics) >= 1 && length(var.topics) <= 20, false)
    error_message = "topics must list between 1 and 20 topics, or be null. The provider treats an empty list as unset, so it can't remove all topics."
  }

  validation {
    condition     = var.topics == null || alltrue([for t in coalesce(var.topics, []) : can(regex("^[a-z0-9][a-z0-9-]{0,49}$", t))])
    error_message = "Each topic must be lowercase letters, digits and hyphens, start with a letter or digit, and be at most 50 characters."
  }
}

variable "actions_enabled" {
  type        = bool
  default     = null
  description = "Whether GitHub Actions is enabled. Setting this or any of the next five inputs makes the module manage the repository's Actions policy, with Actions enabled unless this is false. All null (the default) leaves the policy as it is on GitHub. Changing them all back to null resets the policy to enabled with all actions allowed, because the provider does that when it stops managing it."
}

variable "allowed_actions" {
  type        = string
  default     = null
  description = "Which actions may run: all, local_only or selected. Required when the Actions policy is managed, unless actions_enabled is false."

  validation {
    condition     = var.allowed_actions == null || contains(["all", "local_only", "selected"], coalesce(var.allowed_actions, "none"))
    error_message = "allowed_actions must be \"all\", \"local_only\" or \"selected\", or null."
  }
}

variable "github_owned_actions_allowed" {
  type        = bool
  default     = null
  description = "Whether actions owned by GitHub may run. Required when allowed_actions = \"selected\", otherwise ignored."
}

variable "verified_actions_allowed" {
  type        = bool
  default     = null
  description = "Whether Marketplace actions by verified creators may run. Used only when allowed_actions = \"selected\". Defaults to false."
}

variable "action_patterns_allowed" {
  type        = set(string)
  default     = null
  description = "Patterns of other actions that may run, such as \"my-org/*\". Used only when allowed_actions = \"selected\". Defaults to none."
}

variable "sha_pinning_required" {
  type        = bool
  default     = null
  description = "Whether actions must be pinned to a full-length commit SHA. The provider can't turn this off once it is on: false only works where it is already off."
}

variable "default_workflow_permissions" {
  type        = string
  default     = null
  description = "Default GITHUB_TOKEN permissions: read or write. Setting this or can_approve_pull_request_reviews makes the module manage both, using \"read\" and false for an unset one. Both null (the default) leaves them as they are on GitHub. Changing them back to null resets them to \"read\" and false."

  validation {
    condition     = var.default_workflow_permissions == null || contains(["read", "write"], coalesce(var.default_workflow_permissions, "none"))
    error_message = "default_workflow_permissions must be \"read\" or \"write\", or null."
  }
}

variable "can_approve_pull_request_reviews" {
  type        = bool
  default     = null
  description = "Whether GitHub Actions can create and approve pull requests. See default_workflow_permissions."
}

variable "rulesets" {
  description = <<-EOT
    Repository rulesets, keyed by ruleset name. Each ruleset targets branches
    (default) or tags. `include` defaults to the default branch for branch
    rulesets and to all tags for tag rulesets. Rulesets on private
    repositories need a paid GitHub plan.
  EOT
  nullable    = false
  default     = {}
  # BEGIN shared-ruleset-type: keep identical in repository/ and repositories/
  # (scripts/check-type-drift.py). The rules object is also shared with organization/.
  type = map(object({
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
  }))
  # END shared-ruleset-type

  validation {
    condition     = alltrue([for r in values(var.rulesets) : r == null || contains(["branch", "tag"], r.target)])
    error_message = "Ruleset target must be \"branch\" or \"tag\". Push rulesets are not supported."
  }

  validation {
    condition     = alltrue([for r in values(var.rulesets) : r == null || contains(["active", "disabled"], r.enforcement)])
    error_message = "Ruleset enforcement must be \"active\" or \"disabled\". \"evaluate\" needs GitHub Enterprise and is not supported."
  }

  validation {
    condition = alltrue(flatten([for r in values(var.rulesets) : r == null ? [] : [
      for a in r.bypass_actors : contains(["Integration", "OrganizationAdmin", "RepositoryRole", "Team", "DeployKey", "User"], a.actor_type)
    ]]))
    error_message = "Bypass actor actor_type must be one of Integration, OrganizationAdmin, RepositoryRole, Team, DeployKey or User."
  }

  validation {
    condition = alltrue(flatten([for r in values(var.rulesets) : r == null ? [] : [
      for a in r.bypass_actors : contains(["always", "pull_request"], a.bypass_mode)
    ]]))
    error_message = "Bypass actor bypass_mode must be \"always\" or \"pull_request\"."
  }

  validation {
    condition = alltrue([for r in values(var.rulesets) : r == null || try(
      length(r.rules.required_status_checks.checks) > 0, true
    )])
    error_message = "required_status_checks.checks must list at least one check."
  }
}

variable "teams" {
  type        = map(string)
  default     = {}
  nullable    = false
  description = <<-EOT
    Team access to the repository: team slug (or a key of team_ids) to
    permission, one of pull, triage, push, maintain or admin. Access granted
    outside this map is left alone. A null permission means no access is
    managed for that team. Code owners need push or higher.
  EOT

  validation {
    condition     = alltrue([for p in values(var.teams) : p == null || contains(["pull", "triage", "push", "maintain", "admin"], coalesce(p, "none"))])
    error_message = "Each team permission must be pull, triage, push, maintain or admin (or null). Custom repository roles need GitHub Enterprise and are not supported."
  }
}

variable "collaborators" {
  type        = map(string)
  default     = {}
  nullable    = false
  description = <<-EOT
    Direct collaborators: GitHub username to permission, one of pull, triage,
    push, maintain or admin. Collaborators not listed are left alone. A null
    permission means no access is managed for that user. A user who isn't a
    collaborator yet is sent an invitation.
  EOT

  validation {
    condition     = alltrue([for p in values(var.collaborators) : p == null || contains(["pull", "triage", "push", "maintain", "admin"], coalesce(p, "none"))])
    error_message = "Each collaborator permission must be pull, triage, push, maintain or admin (or null). Custom repository roles need GitHub Enterprise and are not supported."
  }
}

variable "detect_unmanaged_access" {
  type        = bool
  default     = false
  nullable    = false
  description = <<-EOT
    Warn at plan about direct collaborators and teams with access to the
    repository that collaborators and teams don't declare, such as access
    granted by hand. Nothing is changed. Plans then read the repository's
    collaborators and teams, so the token must be able to list them.
  EOT
}

variable "app_installations" {
  type        = map(string)
  default     = {}
  nullable    = false
  description = <<-EOT
    GitHub App installations to add the repository to: a name of your choosing,
    such as the App's slug, to the installation ID. Each installation must
    already exist and be set to selected repositories. Installations not listed
    are left alone, and a null ID is not managed. Removing one removes the
    repository from the installation. Needs a personal access token: the
    provider can't do this when it authenticates as a GitHub App.
  EOT

  validation {
    condition     = alltrue([for id in values(var.app_installations) : id == null || can(regex("^[1-9][0-9]*$", coalesce(id, "0")))])
    error_message = "Each app installation ID must be a number, such as \"12345678\": the number at the end of the installation's settings URL."
  }

  validation {
    condition     = length(distinct([for id in values(var.app_installations) : id if id != null])) == length([for id in values(var.app_installations) : id if id != null])
    error_message = "Each app installation can be listed only once."
  }
}

variable "deploy_keys" {
  description = <<-EOT
    Deploy keys, keyed by title: an SSH public key and whether it is read-only
    (the default). Keys not listed are left alone. A null key is not managed.
    Changing a key or read_only replaces the deploy key. GitHub rejects a
    public key that is already used by another repository or by a user.
  EOT
  nullable    = false
  default     = {}
  type = map(object({
    key       = string
    read_only = optional(bool, true)
  }))

  validation {
    condition = alltrue([
      for k in values(var.deploy_keys) : k == null || can(regex("^(ssh-(ed25519|rsa)|ecdsa-sha2-nistp(256|384|521)|sk-(ssh-ed25519|ecdsa-sha2-nistp256)@openssh\\.com) [A-Za-z0-9+/]+=*( .*)?$", trimspace(try(k.key, ""))))
    ])
    error_message = "Each deploy key must be an OpenSSH public key (ssh-ed25519, ssh-rsa, ecdsa-sha2-nistp256/384/521 or a security key type), such as the contents of id_ed25519.pub."
  }

  validation {
    # Compare the type and key, ignoring the comment.
    condition = length(distinct([
      for k in values(var.deploy_keys) : try(regex("^\\S+\\s+\\S+", trimspace(k.key)), k.key) if k != null
    ])) == length([for k in values(var.deploy_keys) : k if k != null])
    error_message = "Each deploy key must use a different public key. GitHub doesn't allow the same key twice."
  }
}

variable "team_ids" {
  type        = map(string)
  default     = {}
  nullable    = false
  description = "Team IDs by key, normally the organization module's team_ids output. Keys of teams found here use that ID, which also makes Terraform create the team first. Other keys are used as team slugs."
}

variable "labels" {
  description = <<-EOT
    Issue labels to manage, keyed by label name. Labels not listed are left
    alone. A null label is not managed. Labels that already exist must be
    imported first, including GitHub's default labels (such as bug and
    wontfix). Removing a managed label deletes it from GitHub, and from every
    issue and pull request that has it.
  EOT
  nullable    = false
  default     = {}
  # BEGIN shared-label-type: keep identical in repository/ and repositories/
  # (scripts/check-type-drift.py).
  type = map(object({
    color       = string
    description = optional(string, "")
  }))
  # END shared-label-type

  validation {
    condition     = alltrue([for l in values(var.labels) : l == null || can(regex("^[0-9a-f]{6}$", l.color))])
    error_message = "Each label color must be 6 lowercase hex digits without a leading \"#\", such as \"d73a4a\"."
  }

  validation {
    condition     = alltrue([for name in keys(var.labels) : length(name) >= 1 && length(name) <= 50 && trimspace(name) == name])
    error_message = "Each label name must be 1 to 50 characters, without leading or trailing spaces."
  }

  validation {
    condition     = alltrue([for l in values(var.labels) : l == null || length(try(coalesce(l.description, ""), "")) <= 100])
    error_message = "Each label description must be at most 100 characters."
  }

  validation {
    condition = (
      length(distinct([for name, l in var.labels : lower(name) if l != null])) ==
      length([for name, l in var.labels : name if l != null])
    )
    error_message = "Label names must be unique ignoring case, because GitHub label names are case-insensitive."
  }
}

variable "milestones" {
  description = <<-EOT
    Milestones to manage, keyed by title. Milestones not listed are left alone.
    A null milestone is not managed. due_date is YYYY-MM-DD, and state is open
    (the default) or closed. Milestones that already exist must be imported
    first. Removing a managed milestone deletes it from GitHub, and from every
    issue and pull request that has it: set state to closed to keep it.
  EOT
  nullable    = false
  default     = {}
  # BEGIN shared-milestone-type: keep identical in repository/ and repositories/
  # (scripts/check-type-drift.py).
  type = map(object({
    description = optional(string, "")
    due_date    = optional(string)
    state       = optional(string, "open")
  }))
  # END shared-milestone-type

  validation {
    condition     = alltrue([for title in keys(var.milestones) : length(title) >= 1 && trimspace(title) == title])
    error_message = "Each milestone title must be at least 1 character, without leading or trailing spaces."
  }

  validation {
    # formatdate also rejects dates that don't exist, such as 2026-02-30.
    condition = alltrue([
      for m in values(var.milestones) : try(m.due_date, null) == null || can(formatdate("YYYY-MM-DD", "${m.due_date}T00:00:00Z"))
    ])
    error_message = "Each milestone due_date must be a valid date in YYYY-MM-DD format, such as \"2027-03-31\"."
  }

  validation {
    condition     = alltrue([for m in values(var.milestones) : contains(["open", "closed"], try(m.state, "open"))])
    error_message = "Each milestone state must be \"open\" or \"closed\"."
  }
}

variable "environments" {
  description = <<-EOT
    Deployment environments to manage, keyed by name. Environments not listed
    are left alone. A null environment is not managed. wait_timer is in minutes.
    reviewers.teams takes keys of team_ids or numeric team IDs, and
    reviewers.users takes numeric user IDs. branch_patterns and tag_patterns
    limit which branches and tags can deploy: with neither, all of them can.
    Removing a managed environment deletes it from GitHub, with its secrets and
    variables.
  EOT
  nullable    = false
  default     = {}
  # BEGIN shared-environment-type: keep identical in repository/ and
  # repositories/ (scripts/check-type-drift.py).
  type = map(object({
    wait_timer          = optional(number, 0)
    can_admins_bypass   = optional(bool, true)
    prevent_self_review = optional(bool, false)
    reviewers = optional(object({
      teams = optional(set(string), [])
      users = optional(set(number), [])
    }), {})
    branch_patterns = optional(set(string), [])
    tag_patterns    = optional(set(string), [])
  }))
  # END shared-environment-type

  validation {
    condition     = alltrue([for name in keys(var.environments) : length(name) >= 1 && length(name) <= 255 && trimspace(name) == name])
    error_message = "Each environment name must be 1 to 255 characters, without leading or trailing spaces."
  }

  validation {
    condition = (
      length(distinct([for name, e in var.environments : lower(name) if e != null])) ==
      length([for name, e in var.environments : name if e != null])
    )
    error_message = "Environment names must be unique ignoring case, because GitHub environment names are case-insensitive."
  }

  validation {
    condition = alltrue([
      for e in values(var.environments) : e.wait_timer >= 0 && e.wait_timer <= 43200 && floor(e.wait_timer) == e.wait_timer if e != null
    ])
    error_message = "Each environment wait_timer must be a whole number of minutes from 0 to 43200 (30 days)."
  }

  validation {
    condition     = alltrue([for e in values(var.environments) : length(e.reviewers.teams) + length(e.reviewers.users) <= 6 if e != null])
    error_message = "Each environment can have at most 6 reviewers, counting teams and users together."
  }

  validation {
    condition = alltrue([
      for e in values(var.environments) : !e.prevent_self_review || length(e.reviewers.teams) + length(e.reviewers.users) > 0 if e != null
    ])
    error_message = "An environment with prevent_self_review = true needs at least one reviewer."
  }

  validation {
    condition = alltrue(flatten([
      for e in values(var.environments) : [
        for p in setunion(e.branch_patterns, e.tag_patterns) : can(regex("^[^\\s:]+$", p)) && !startswith(p, "refs/")
      ] if e != null
    ]))
    error_message = "Each environment branch or tag pattern must be a name pattern such as \"main\" or \"v*\", without spaces, colons or a refs/ prefix."
  }
}
