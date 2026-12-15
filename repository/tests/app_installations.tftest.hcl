mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "no_app_installations_by_default" {
  command = plan

  assert {
    condition     = length(github_app_installation_repository.this) == 0
    error_message = "No app installations should be managed when app_installations is empty."
  }
}

run "app_installations_follow_inputs" {
  command = plan

  variables {
    app_installations = {
      renovate = "12345678"
      deployer = 87654321
    }
  }

  assert {
    condition = (
      github_app_installation_repository.this["renovate"].installation_id == "12345678" &&
      github_app_installation_repository.this["renovate"].repository == "test-repo" &&
      github_app_installation_repository.this["deployer"].installation_id == "87654321"
    )
    error_message = "The repository should be added to each listed installation."
  }

  assert {
    condition     = output.app_installations == { renovate = "12345678", deployer = "87654321" }
    error_message = "The app_installations output should show each installation's ID."
  }
}

run "null_app_installation_is_ignored" {
  command = plan

  variables {
    app_installations = { kept = "12345678", removed = null }
  }

  assert {
    condition     = keys(github_app_installation_repository.this) == ["kept"]
    error_message = "A null app installation should not be managed."
  }
}

run "rejects_an_app_slug_as_id" {
  command = plan

  variables {
    app_installations = { renovate = "renovate" }
  }

  expect_failures = [var.app_installations]
}

run "rejects_the_same_installation_twice" {
  command = plan

  variables {
    app_installations = { renovate = "12345678", bot = "12345678" }
  }

  expect_failures = [var.app_installations]
}
