mock_provider "github" {}

override_data {
  target = data.github_organization.this
  values = {
    plan = "team"
  }
}

override_data {
  target = data.github_organization_app_installations.this
  values = {
    # OpenTofu needs every attribute of each installation.
    installations = [
      {
        id                   = 111
        app_slug             = "renovate"
        repository_selection = "selected"
        app_id               = 1001
        client_id            = "Iv1.renovate"
        target_id            = 1
        target_type          = "Organization"
        suspended            = false
        events               = []
        permissions          = {}
        single_file_paths    = []
        created_at           = "2026-01-01T00:00:00Z"
        updated_at           = "2026-01-01T00:00:00Z"
      },
      {
        id                   = 222
        app_slug             = "deployer"
        repository_selection = "selected"
        app_id               = 1002
        client_id            = "Iv1.deployer"
        target_id            = 1
        target_type          = "Organization"
        suspended            = false
        events               = []
        permissions          = {}
        single_file_paths    = []
        created_at           = "2026-01-01T00:00:00Z"
        updated_at           = "2026-01-01T00:00:00Z"
      },
      {
        id                   = 333
        app_slug             = "everywhere"
        repository_selection = "all"
        app_id               = 1003
        client_id            = "Iv1.everywhere"
        target_id            = 1
        target_type          = "Organization"
        suspended            = false
        events               = []
        permissions          = {}
        single_file_paths    = []
        created_at           = "2026-01-01T00:00:00Z"
        updated_at           = "2026-01-01T00:00:00Z"
      },
    ]
  }
}

variables {
  owner            = "test-org"
  default_profiles = ["base"]

  profiles = {
    base     = { app_installations = { renovate = "111" } }
    deployed = { app_installations = { deployer = "222" } }
  }

  repositories = {
    inherits = {}
    adds     = { profiles = ["deployed"] }
    opts-out = { app_installations = { renovate = null } }
  }
}

run "app_installations_merge_by_key" {
  command = plan

  assert {
    condition     = output.repositories["inherits"].app_installations == { renovate = "111" }
    error_message = "App installations should be inherited from default profiles."
  }

  assert {
    condition     = output.repositories["adds"].app_installations == { renovate = "111", deployer = "222" }
    error_message = "A profile's app installations should add to earlier ones."
  }

  assert {
    condition     = output.repositories["opts-out"].app_installations == {}
    error_message = "A null app installation should remove the inherited one."
  }

  assert {
    condition     = length(data.github_organization_app_installations.this) == 1
    error_message = "Installations should be looked up when one is used."
  }
}

run "installations_are_not_looked_up_when_unused" {
  command = plan

  variables {
    default_profiles = []
    repositories     = { api = {}, web = { profiles = ["deployed"], app_installations = { deployer = null } } }
  }

  assert {
    condition     = length(data.github_organization_app_installations.this) == 0
    error_message = "Installations should not be looked up when none is used, because that needs an organization owner."
  }
}

run "rejects_an_installation_not_in_the_organization" {
  command = plan

  variables {
    repositories = { api = { app_installations = { unknown = "999" } } }
  }

  expect_failures = [data.github_organization_app_installations.this]
}

run "rejects_an_installation_set_to_all_repositories" {
  command = plan

  variables {
    repositories = { api = { app_installations = { everywhere = "333" } } }
  }

  expect_failures = [data.github_organization_app_installations.this]
}
