mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "unmanaged_by_default" {
  command = plan

  assert {
    condition     = length(github_actions_repository_permissions.this) == 0 && length(github_workflow_repository_permissions.this) == 0
    error_message = "Actions settings should not be managed unless an input is set."
  }
}

run "sha_pinning" {
  command = plan

  variables {
    allowed_actions      = "all"
    sha_pinning_required = true
  }

  assert {
    condition = (
      github_actions_repository_permissions.this[0].repository == "test-repo" &&
      github_actions_repository_permissions.this[0].enabled == true &&
      github_actions_repository_permissions.this[0].allowed_actions == "all" &&
      github_actions_repository_permissions.this[0].sha_pinning_required == true &&
      length(github_actions_repository_permissions.this[0].allowed_actions_config) == 0
    )
    error_message = "The Actions policy should follow the inputs, with Actions enabled."
  }

  assert {
    condition     = length(github_workflow_repository_permissions.this) == 0
    error_message = "The Actions policy inputs should not make the module manage workflow permissions."
  }
}

run "selected_actions" {
  command = plan

  variables {
    allowed_actions              = "selected"
    github_owned_actions_allowed = true
    action_patterns_allowed      = ["my-org/*"]
  }

  assert {
    condition = (
      github_actions_repository_permissions.this[0].allowed_actions_config[0].github_owned_allowed == true &&
      github_actions_repository_permissions.this[0].allowed_actions_config[0].verified_allowed == false &&
      github_actions_repository_permissions.this[0].allowed_actions_config[0].patterns_allowed == toset(["my-org/*"])
    )
    error_message = "Selected actions should follow the inputs, without verified creators by default."
  }
}

run "selected_inputs_are_ignored_otherwise" {
  command = plan

  variables {
    allowed_actions              = "local_only"
    github_owned_actions_allowed = true
    action_patterns_allowed      = ["my-org/*"]
  }

  assert {
    condition     = length(github_actions_repository_permissions.this[0].allowed_actions_config) == 0
    error_message = "The selected-actions inputs should only apply when allowed_actions is selected."
  }
}

run "disabled_does_not_need_allowed_actions" {
  command = plan

  variables {
    actions_enabled = false
  }

  assert {
    condition     = github_actions_repository_permissions.this[0].enabled == false && github_actions_repository_permissions.this[0].allowed_actions == null
    error_message = "actions_enabled = false should disable Actions on its own."
  }
}

run "disabled_drops_the_rest_of_the_policy" {
  command = plan

  variables {
    actions_enabled              = false
    allowed_actions              = "selected"
    github_owned_actions_allowed = true
  }

  assert {
    condition     = github_actions_repository_permissions.this[0].allowed_actions == null && length(github_actions_repository_permissions.this[0].allowed_actions_config) == 0
    error_message = "The provider doesn't send allowed_actions while Actions is disabled, so it should be unset."
  }
}

run "requires_explicit_allowed_actions" {
  command = plan

  variables {
    sha_pinning_required = true
  }

  expect_failures = [github_actions_repository_permissions.this]
}

run "selected_requires_github_owned" {
  command = plan

  variables {
    allowed_actions = "selected"
  }

  expect_failures = [github_actions_repository_permissions.this]
}

run "rejects_unknown_values" {
  command = plan

  variables {
    allowed_actions              = "some"
    default_workflow_permissions = "admin"
  }

  expect_failures = [
    var.allowed_actions,
    var.default_workflow_permissions,
  ]
}

run "workflow_permissions_follow_inputs" {
  command = plan

  variables {
    default_workflow_permissions     = "write"
    can_approve_pull_request_reviews = true
  }

  assert {
    condition = (
      github_workflow_repository_permissions.this[0].repository == "test-repo" &&
      github_workflow_repository_permissions.this[0].default_workflow_permissions == "write" &&
      github_workflow_repository_permissions.this[0].can_approve_pull_request_reviews == true
    )
    error_message = "Workflow permissions should follow the inputs."
  }

  assert {
    condition     = length(github_actions_repository_permissions.this) == 0
    error_message = "Workflow permissions should not make the module manage the Actions policy."
  }
}

run "workflow_permissions_default_to_least_privilege" {
  command = plan

  variables {
    default_workflow_permissions = "read"
  }

  assert {
    condition     = github_workflow_repository_permissions.this[0].can_approve_pull_request_reviews == false
    error_message = "Actions should not be able to approve pull requests unless asked for."
  }
}

run "approval_alone_keeps_read_token" {
  command = plan

  variables {
    can_approve_pull_request_reviews = true
  }

  assert {
    condition     = github_workflow_repository_permissions.this[0].default_workflow_permissions == "read"
    error_message = "An unset default_workflow_permissions should be read when managed."
  }
}
