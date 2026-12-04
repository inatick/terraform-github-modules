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

  profiles = {
    base = {
      collaborators = { vendor-admin = "admin", vendor-dev = "push" }
    }
    maintain-dev = {
      collaborators = { vendor-dev = "maintain" }
    }
    no-collaborators = {
      settings = { has_wiki = true }
    }
  }

  repositories = {
    inherits   = { profiles = ["no-collaborators"] }
    overrides  = { profiles = ["maintain-dev"], collaborators = { vendor-dev = "triage", auditor = "pull" } }
    by-profile = { profiles = ["maintain-dev"] }
    opts-out   = { collaborators = { vendor-admin = null } }
  }
}

run "collaborators_merge_by_username" {
  command = plan

  assert {
    condition     = output.resolved["inherits"].collaborators == { vendor-admin = "admin", vendor-dev = "push" }
    error_message = "Collaborators should be inherited from default profiles, and a profile without collaborators must not reset them."
  }

  assert {
    condition     = output.resolved["by-profile"].collaborators == { vendor-admin = "admin", vendor-dev = "maintain" }
    error_message = "A later profile's permission should win."
  }

  assert {
    condition     = output.resolved["overrides"].collaborators == { vendor-admin = "admin", vendor-dev = "triage", auditor = "pull" }
    error_message = "A repository's own collaborators should override every profile."
  }

  assert {
    condition     = output.resolved["opts-out"].collaborators == { vendor-dev = "push" }
    error_message = "A null permission should remove inherited access."
  }
}

run "collaborators_reach_the_repository_module" {
  command = plan

  assert {
    condition     = alltrue([for name, r in output.resolved : output.repositories[name].collaborators == r.collaborators])
    error_message = "Collaborator access should be created from the resolved configuration."
  }
}
