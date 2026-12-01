mock_provider "github" {}

override_data {
  target = data.github_organization.this
  values = {
    plan = "free"
  }
}

variables {
  owner            = "test-org"
  default_profiles = ["actions"]

  profiles = {
    actions = {
      settings = {
        allowed_actions              = "selected"
        github_owned_actions_allowed = true
        verified_actions_allowed     = true
        action_patterns_allowed      = ["my-org/*"]
        sha_pinning_required         = true
        default_workflow_permissions = "read"
      }
    }
  }

  repositories = {
    inherits = {}
    all      = { settings = { allowed_actions = "all" } }
    disabled = { settings = { actions_enabled = false } }
    releases = { settings = { can_approve_pull_request_reviews = true } }
  }
}

run "actions_settings_merge_key_by_key" {
  command = plan

  assert {
    condition     = output.resolved["inherits"].settings.sha_pinning_required == true && output.resolved["inherits"].settings.action_patterns_allowed == toset(["my-org/*"])
    error_message = "Actions settings should be inherited from profiles."
  }

  assert {
    condition     = output.resolved["all"].settings.allowed_actions == "all" && output.resolved["all"].settings.sha_pinning_required == true
    error_message = "Overriding one Actions setting should keep the others."
  }

  assert {
    condition     = output.resolved["disabled"].settings.actions_enabled == false && output.resolved["disabled"].settings.allowed_actions == "selected"
    error_message = "A repository should be able to disable Actions, keeping the profile's other settings."
  }

  assert {
    condition     = output.resolved["releases"].settings.can_approve_pull_request_reviews == true && output.resolved["releases"].settings.default_workflow_permissions == "read"
    error_message = "Workflow permissions should merge key by key."
  }
}
