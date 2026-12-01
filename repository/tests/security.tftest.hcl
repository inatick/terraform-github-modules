mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "unmanaged_by_default" {
  command = plan

  assert {
    condition     = length(github_repository_dependabot_security_updates.this) == 0 && !local.manage_secret_scanning
    error_message = "Security updates and secret scanning should not be managed unless set."
  }
}

run "secret_scanning_on" {
  command = plan

  variables {
    is_private                      = false
    secret_scanning                 = true
    secret_scanning_push_protection = true
  }

  assert {
    condition = (
      github_repository.this.security_and_analysis[0].secret_scanning[0].status == "enabled" &&
      github_repository.this.security_and_analysis[0].secret_scanning_push_protection[0].status == "enabled"
    )
    error_message = "Secret scanning and push protection should be enabled."
  }
}

run "secret_scanning_without_push_protection" {
  command = plan

  variables {
    is_private                      = false
    secret_scanning                 = true
    secret_scanning_push_protection = false
  }

  assert {
    condition = (
      github_repository.this.security_and_analysis[0].secret_scanning[0].status == "enabled" &&
      github_repository.this.security_and_analysis[0].secret_scanning_push_protection[0].status == "disabled"
    )
    error_message = "Each status should follow its own input."
  }
}

run "rejects_secret_scanning_alone" {
  command = plan

  variables {
    secret_scanning = true
  }

  expect_failures = [github_repository.this]
}

run "rejects_push_protection_alone" {
  command = plan

  variables {
    secret_scanning_push_protection = true
  }

  expect_failures = [github_repository.this]
}

run "security_updates_with_alerts" {
  command = plan

  variables {
    vulnerability_alerts        = true
    dependabot_security_updates = true
  }

  assert {
    condition     = github_repository_dependabot_security_updates.this[0].enabled == true && github_repository_dependabot_security_updates.this[0].repository == "test-repo"
    error_message = "Security updates should be enabled on this repository."
  }
}

run "security_updates_with_unmanaged_alerts" {
  command = plan

  variables {
    dependabot_security_updates = true
  }

  assert {
    condition     = length(github_repository_dependabot_security_updates.this) == 1 && length(github_repository_vulnerability_alerts.this) == 0
    error_message = "Alerts may already be on outside this module, so leaving them unset is allowed."
  }
}

run "security_updates_can_be_disabled" {
  command = plan

  variables {
    vulnerability_alerts        = false
    dependabot_security_updates = false
  }

  assert {
    condition     = github_repository_dependabot_security_updates.this[0].enabled == false
    error_message = "dependabot_security_updates = false should manage security updates as off."
  }
}

run "rejects_security_updates_without_alerts" {
  command = plan

  variables {
    vulnerability_alerts        = false
    dependabot_security_updates = true
  }

  expect_failures = [github_repository_dependabot_security_updates.this]
}
