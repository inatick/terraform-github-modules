mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "no_collaborators_by_default" {
  command = plan

  assert {
    condition     = length(github_repository_collaborator.this) == 0
    error_message = "No collaborators should be managed when collaborators is empty."
  }
}

run "collaborators_get_their_permission" {
  command = plan

  variables {
    collaborators = { octocat = "push", hubot = "admin" }
  }

  assert {
    condition     = toset(keys(github_repository_collaborator.this)) == toset(["octocat", "hubot"])
    error_message = "Only the users in the collaborators input should get access."
  }

  assert {
    condition     = github_repository_collaborator.this["octocat"].username == "octocat" && github_repository_collaborator.this["octocat"].permission == "push" && github_repository_collaborator.this["octocat"].repository == "test-repo"
    error_message = "A collaborator should get the listed permission on this repository."
  }

  assert {
    condition     = output.collaborators["octocat"] == "push" && output.collaborators["hubot"] == "admin"
    error_message = "The collaborators output should show each permission."
  }
}

run "accepts_every_permission" {
  command = plan

  variables {
    collaborators = { a = "pull", b = "triage", c = "push", d = "maintain", e = "admin" }
  }

  assert {
    condition     = length(github_repository_collaborator.this) == 5
    error_message = "Every built-in permission should be accepted."
  }
}

run "null_permission_is_ignored" {
  command = plan

  variables {
    collaborators = { kept = "pull", removed = null }
  }

  assert {
    condition     = keys(github_repository_collaborator.this) == ["kept"]
    error_message = "A null permission should not create collaborator access."
  }
}

run "rejects_unknown_permission" {
  command = plan

  variables {
    collaborators = { octocat = "write" }
  }

  expect_failures = [var.collaborators]
}
