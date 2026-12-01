mock_provider "github" {}

override_data {
  target = data.github_organization.this
  values = {
    plan = "team"
  }
}

variables {
  owner            = "test-org"
  default_profiles = ["base"]
  team_ids         = { platform = "1234" }

  profiles = {
    base = {
      teams = { platform = "push", security = "pull" }
    }
    admin-platform = {
      teams = { platform = "admin" }
    }
    no-teams = {
      settings = { has_wiki = true }
    }
  }

  repositories = {
    inherits   = { profiles = ["no-teams"] }
    overrides  = { profiles = ["admin-platform"], teams = { platform = "maintain", docs = "triage" } }
    by-profile = { profiles = ["admin-platform"] }
    opts-out   = { teams = { platform = null } }
  }
}

run "teams_merge_by_key" {
  command = plan

  assert {
    condition     = output.resolved["inherits"].teams == { platform = "push", security = "pull" }
    error_message = "Teams should be inherited from default profiles, and a profile without teams must not reset them."
  }

  assert {
    condition     = output.resolved["by-profile"].teams == { platform = "admin", security = "pull" }
    error_message = "A later profile's permission should win."
  }

  assert {
    condition     = output.resolved["overrides"].teams == { platform = "maintain", security = "pull", docs = "triage" }
    error_message = "A repository's own teams should override every profile."
  }

  assert {
    condition     = output.resolved["opts-out"].teams == { security = "pull" }
    error_message = "A null permission should remove inherited access."
  }
}

run "teams_reach_the_repository_module" {
  command = plan

  assert {
    condition     = alltrue([for name, r in output.resolved : output.repositories[name].teams == r.teams])
    error_message = "Team access should be created from the resolved configuration."
  }
}
