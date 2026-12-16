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
      settings = { detect_unmanaged_access = true }
    }
  }

  repositories = {
    detected  = {}
    opts-out  = { settings = { detect_unmanaged_access = false } }
    unrelated = { settings = { has_wiki = true } }
  }
}

run "off_by_default" {
  command = plan

  variables {
    default_profiles = []
    repositories = {
      default = {}
    }
  }

  assert {
    condition     = try(output.resolved["default"].settings.detect_unmanaged_access, null) == null
    error_message = "Detection should be left to the repository module's default (off) unless a layer sets it."
  }
}

# apply, so the mocked repositories exist and detection reads their (empty)
# collaborators and teams. With plan their checks would be known after apply.
run "detection_merges_like_other_settings" {
  command = apply

  assert {
    condition     = output.resolved["detected"].settings.detect_unmanaged_access == true
    error_message = "A profile should turn detection on for the repositories that use it."
  }

  assert {
    condition     = output.resolved["opts-out"].settings.detect_unmanaged_access == false
    error_message = "A repository should be able to turn off detection a profile turned on."
  }

  assert {
    condition     = output.resolved["unrelated"].settings.detect_unmanaged_access == true && output.resolved["unrelated"].settings.has_wiki == true
    error_message = "A repository that sets other settings should keep the profile's detection."
  }
}
