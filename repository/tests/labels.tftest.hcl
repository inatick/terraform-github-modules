mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "no_labels_by_default" {
  command = plan

  assert {
    condition     = length(github_issue_label.this) == 0
    error_message = "No labels should be managed when labels is empty."
  }
}

run "labels_follow_inputs" {
  command = plan

  variables {
    labels = {
      needs-triage = { color = "fbca04", description = "Needs evaluation" }
      "type: bug"  = { color = "d73a4a" }
    }
  }

  assert {
    condition = (
      github_issue_label.this["needs-triage"].repository == "test-repo" &&
      github_issue_label.this["needs-triage"].name == "needs-triage" &&
      github_issue_label.this["needs-triage"].color == "fbca04" &&
      github_issue_label.this["needs-triage"].description == "Needs evaluation"
    )
    error_message = "Labels should be named after their keys and follow the inputs."
  }

  assert {
    condition     = github_issue_label.this["type: bug"].description == ""
    error_message = "A label's description should default to empty."
  }

  assert {
    condition     = output.labels == { needs-triage = "fbca04", "type: bug" = "d73a4a" }
    error_message = "The labels output should show each label's color."
  }
}

run "null_label_is_ignored" {
  command = plan

  variables {
    labels = {
      kept    = { color = "ffffff" }
      removed = null
    }
  }

  assert {
    condition     = keys(github_issue_label.this) == ["kept"]
    error_message = "A null label should not be managed."
  }
}

run "null_label_can_differ_only_by_case" {
  command = plan

  variables {
    labels = {
      Bug = { color = "ffffff" }
      bug = null
    }
  }

  assert {
    condition     = keys(github_issue_label.this) == ["Bug"]
    error_message = "A label removed with null should not collide with a kept one."
  }
}

run "rejects_hash_in_color" {
  command = plan

  variables {
    labels = { bad = { color = "#ffffff" } }
  }

  expect_failures = [var.labels]
}

run "rejects_uppercase_color" {
  command = plan

  variables {
    labels = { bad = { color = "FFFFFF" } }
  }

  expect_failures = [var.labels]
}

run "rejects_names_that_differ_only_by_case" {
  command = plan

  variables {
    labels = {
      Bug = { color = "ffffff" }
      bug = { color = "ffffff" }
    }
  }

  expect_failures = [var.labels]
}

run "rejects_long_name" {
  command = plan

  variables {
    labels = { (join("", [for i in range(51) : "a"])) = { color = "ffffff" } }
  }

  expect_failures = [var.labels]
}

run "rejects_long_description" {
  command = plan

  variables {
    labels = { bad = { color = "ffffff", description = join("", [for i in range(101) : "a"]) } }
  }

  expect_failures = [var.labels]
}
