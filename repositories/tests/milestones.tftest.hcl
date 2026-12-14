mock_provider "github" {}

override_data {
  target = data.github_organization.this
  values = {
    plan = "free"
  }
}

variables {
  owner            = "test-org"
  default_profiles = ["roadmap"]

  profiles = {
    roadmap = {
      milestones = {
        "2027 Q1" = { description = "First quarter", due_date = "2027-03-31" }
        "2027 Q2" = { due_date = "2027-06-30" }
      }
    }
    q1-done = {
      milestones = { "2027 Q1" = { state = "closed" } }
    }
    no-milestones = {
      settings = { has_wiki = true }
    }
  }

  repositories = {
    inherits = { profiles = ["no-milestones"] }
    closes   = { profiles = ["q1-done"] }
    own      = { profiles = ["q1-done"], milestones = { "2027 Q1" = { due_date = "2027-04-15" }, "v2.0" = {} } }
    opts-out = { milestones = { "2027 Q1" = null } }
  }
}

run "milestones_merge_by_title" {
  command = plan

  assert {
    condition     = { for k, m in output.resolved["inherits"].milestones : k => m.due_date } == { "2027 Q1" = "2027-03-31", "2027 Q2" = "2027-06-30" }
    error_message = "Milestones should be inherited from default profiles, and a profile without milestones must not reset them."
  }

  assert {
    condition = (
      output.resolved["closes"].milestones["2027 Q1"].state == "closed" &&
      output.resolved["closes"].milestones["2027 Q1"].description == "" &&
      output.resolved["closes"].milestones["2027 Q1"].due_date == null
    )
    error_message = "A later profile's milestone should replace an earlier one with the same title as a whole."
  }

  assert {
    condition = (
      keys(output.resolved["own"].milestones) == ["2027 Q1", "2027 Q2", "v2.0"] &&
      output.resolved["own"].milestones["2027 Q1"].due_date == "2027-04-15" &&
      output.resolved["own"].milestones["2027 Q1"].state == "open"
    )
    error_message = "A repository's own milestones should override and add to its profiles'."
  }

  assert {
    condition     = keys(output.resolved["opts-out"].milestones) == ["2027 Q2"]
    error_message = "A null milestone should remove the inherited one."
  }

  assert {
    condition     = keys(output.repositories["own"].milestones) == ["2027 Q1", "2027 Q2", "v2.0"]
    error_message = "Milestones should reach the repository module."
  }
}
