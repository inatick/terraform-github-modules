mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "no_team_access_by_default" {
  command = plan

  assert {
    condition     = length(github_team_repository.this) == 0
    error_message = "No team access should be managed when teams is empty."
  }
}

run "slugs_and_ids" {
  command = plan

  variables {
    teams    = { platform = "push", "Core Team" = "maintain" }
    team_ids = { "Core Team" = "1234", unused = "5678" }
  }

  assert {
    condition     = toset(keys(github_team_repository.this)) == toset(["platform", "Core Team"])
    error_message = "Only the teams in the teams input should get access."
  }

  assert {
    condition     = github_team_repository.this["platform"].team_id == "platform" && github_team_repository.this["platform"].permission == "push" && github_team_repository.this["platform"].repository == "test-repo"
    error_message = "A team that isn't in team_ids should be used as a slug."
  }

  assert {
    condition     = github_team_repository.this["Core Team"].team_id == "1234" && github_team_repository.this["Core Team"].permission == "maintain"
    error_message = "A team in team_ids should use its ID."
  }

  assert {
    condition     = output.teams["platform"] == "push" && output.teams["Core Team"] == "maintain"
    error_message = "The teams output should show each permission."
  }
}

run "accepts_every_permission" {
  command = plan

  variables {
    teams = { a = "pull", b = "triage", c = "push", d = "maintain", e = "admin" }
  }

  assert {
    condition     = length(github_team_repository.this) == 5
    error_message = "Every built-in permission should be accepted."
  }
}

run "null_permission_is_ignored" {
  command = plan

  variables {
    teams = { kept = "pull", removed = null }
  }

  assert {
    condition     = keys(github_team_repository.this) == ["kept"]
    error_message = "A null permission should not create team access."
  }
}

run "rejects_unknown_permission" {
  command = plan

  variables {
    teams = { platform = "write" }
  }

  expect_failures = [var.teams]
}
