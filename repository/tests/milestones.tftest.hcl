mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "no_milestones_by_default" {
  command = plan

  assert {
    condition     = length(github_repository_milestone.this) == 0
    error_message = "No milestones should be managed when milestones is empty."
  }
}

run "milestones_follow_inputs" {
  command = plan

  variables {
    milestones = {
      "v2.0" = { description = "Drop the deprecated API", due_date = "2027-03-31" }
      "v1.0" = { state = "closed" }
    }
  }

  assert {
    condition = (
      github_repository_milestone.this["v2.0"].repository == "test-repo" &&
      github_repository_milestone.this["v2.0"].title == "v2.0" &&
      github_repository_milestone.this["v2.0"].description == "Drop the deprecated API" &&
      github_repository_milestone.this["v2.0"].due_date == "2027-03-31"
    )
    error_message = "Milestones should be titled after their keys and follow the inputs."
  }

  assert {
    condition     = github_repository_milestone.this["v2.0"].state == "open" && github_repository_milestone.this["v1.0"].state == "closed"
    error_message = "Milestones should be open unless state = \"closed\"."
  }

  assert {
    condition     = github_repository_milestone.this["v1.0"].description == "" && github_repository_milestone.this["v1.0"].due_date == null
    error_message = "A milestone's description should default to empty, and its due date to unset."
  }
}

run "owner_comes_from_the_repository" {
  command = apply

  override_resource {
    target = github_repository.this
    values = { full_name = "test-org/test-repo" }
  }

  override_resource {
    target = github_repository_milestone.this
    values = { number = 7 }
  }

  variables {
    milestones = { "v1.0" = {} }
  }

  assert {
    condition     = github_repository_milestone.this["v1.0"].owner == "test-org"
    error_message = "The milestone's owner should be the repository's owner."
  }

  assert {
    condition     = output.milestones == { "v1.0" = 7 }
    error_message = "The milestones output should show each milestone's number."
  }
}

run "null_milestone_is_ignored" {
  command = plan

  variables {
    milestones = { kept = {}, removed = null }
  }

  assert {
    condition     = keys(github_repository_milestone.this) == ["kept"]
    error_message = "A null milestone should not be managed."
  }
}

run "rejects_a_due_date_in_another_format" {
  command = plan

  variables {
    milestones = { "v1.0" = { due_date = "31/03/2027" } }
  }

  expect_failures = [var.milestones]
}

run "rejects_a_due_date_that_does_not_exist" {
  command = plan

  variables {
    milestones = { "v1.0" = { due_date = "2027-02-30" } }
  }

  expect_failures = [var.milestones]
}

run "rejects_an_unknown_state" {
  command = plan

  variables {
    milestones = { "v1.0" = { state = "done" } }
  }

  expect_failures = [var.milestones]
}

run "rejects_a_title_with_surrounding_spaces" {
  command = plan

  variables {
    milestones = { " v1.0" = {} }
  }

  expect_failures = [var.milestones]
}
