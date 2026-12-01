mock_provider "github" {}

override_data {
  target = data.github_organization.this
  values = {
    plan = "free"
  }
}

variables {
  owner            = "test-org"
  default_profiles = ["triage"]

  profiles = {
    triage = {
      labels = {
        needs-triage = { color = "fbca04", description = "Needs evaluation" }
        needs-info   = { color = "d876e3", description = "Waiting on reporter" }
      }
    }
    recolor = {
      labels = { needs-info = { color = "000000" } }
    }
    no-labels = {
      settings = { has_wiki = true }
    }
  }

  repositories = {
    inherits = { profiles = ["no-labels"] }
    recolors = { profiles = ["recolor"] }
    own      = { profiles = ["recolor"], labels = { needs-info = { color = "111111" }, docs = { color = "222222" } } }
    opts-out = { labels = { needs-info = null } }
  }
}

run "labels_merge_by_name" {
  command = plan

  assert {
    condition     = output.repositories["inherits"].labels == { needs-triage = "fbca04", needs-info = "d876e3" }
    error_message = "Labels should be inherited from default profiles, and a profile without labels must not reset them."
  }

  assert {
    condition     = output.repositories["recolors"].labels == { needs-triage = "fbca04", needs-info = "000000" }
    error_message = "A later profile's label should replace an earlier one with the same name."
  }

  assert {
    condition     = output.resolved["recolors"].labels["needs-info"].description == ""
    error_message = "A label should be replaced as a whole, including its description."
  }

  assert {
    condition     = output.repositories["own"].labels == { needs-triage = "fbca04", needs-info = "111111", docs = "222222" }
    error_message = "A repository's own labels should override and add to its profiles'."
  }

  assert {
    condition     = output.repositories["opts-out"].labels == { needs-triage = "fbca04" }
    error_message = "A null label should remove the inherited one."
  }
}
