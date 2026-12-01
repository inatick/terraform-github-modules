# Smoke test: the example configuration plans end to end against a mocked
# provider, using the values in terraform.tfvars.
mock_provider "github" {}

run "example_plans" {
  command = plan

  assert {
    condition     = length(module.repos.repositories) == 3 && length(module.org) == 1
    error_message = "The example should create three repositories and one organization configuration."
  }

  assert {
    condition     = length(module.repos.repositories["terraform-modules"].ruleset_ids) == 1 && length(module.repos.repositories["my-app"].ruleset_ids) == 0
    error_message = "The public module repository should get its ruleset, and my-app should opt out."
  }

  assert {
    condition     = length(module.org["default"].ruleset_ids) == 0
    error_message = "Organization rulesets should be off unless enable_org_rulesets is true."
  }
}

run "actions_settings" {
  command = plan

  assert {
    condition     = alltrue([for r in module.repos.resolved : r.settings.sha_pinning_required && r.settings.default_workflow_permissions == "read"])
    error_message = "Every repository should inherit the base profile's Actions settings."
  }
}

run "security_settings" {
  command = plan

  assert {
    condition     = module.repos.resolved["terraform-modules"].settings.secret_scanning && !contains(keys(module.repos.resolved["my-app"].settings), "secret_scanning")
    error_message = "Only repositories using the public-module profile should get secret scanning."
  }

  assert {
    condition     = alltrue([for r in module.repos.resolved : r.settings.dependabot_security_updates])
    error_message = "Every repository should inherit Dependabot security updates."
  }
}

run "labels" {
  command = plan

  assert {
    condition     = alltrue([for r in module.repos.repositories : r.labels == { needs-triage = "fbca04" }])
    error_message = "Every repository should inherit the base profile's labels."
  }
}

run "team_access" {
  command = plan

  assert {
    condition     = module.repos.repositories["my-app"].teams == { engineering = "push" }
    error_message = "Repositories should inherit team access from the base profile."
  }

  assert {
    condition     = module.repos.repositories["internal-tools"].teams == { engineering = "maintain", product = "pull" }
    error_message = "A repository's own teams should override and add to the profile's."
  }
}

run "team_access_without_org_config" {
  command = plan

  variables {
    org_config = null
  }

  assert {
    condition     = length(module.org) == 0 && module.repos.repositories["my-app"].teams == { engineering = "push" }
    error_message = "Without org_config, teams should be used as slugs."
  }
}

run "free_plan_skips_private_rulesets" {
  command = plan

  override_data {
    target = module.repos.data.github_organization.this
    values = { plan = "free" }
  }

  assert {
    condition     = module.repos.skipped_rulesets == tolist(["internal-tools"])
    error_message = "On GitHub Free with skip, only the private repository with rulesets should lose them."
  }
}

run "org_rulesets_when_enabled" {
  command = plan

  variables {
    enable_org_rulesets = true
  }

  assert {
    condition     = keys(module.org["default"].ruleset_ids) == ["protect-default-branches"]
    error_message = "Organization rulesets should be created when enable_org_rulesets is true."
  }
}
