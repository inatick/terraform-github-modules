# The organization is on GitHub Free, where secret scanning only works on public
# repositories.
mock_provider "github" {}

override_data {
  target = data.github_organization.this
  values = {
    plan = "free"
  }
}

variables {
  owner            = "test-org"
  default_profiles = ["secure"]

  profiles = {
    secure = {
      settings = {
        vulnerability_alerts            = true
        dependabot_security_updates     = true
        secret_scanning                 = true
        secret_scanning_push_protection = true
      }
    }
  }

  repositories = {
    public = { settings = { is_private = false } }
  }
}

run "public_repositories_inherit" {
  command = plan

  assert {
    condition     = output.resolved["public"].settings.secret_scanning == true && output.resolved["public"].settings.dependabot_security_updates == true
    error_message = "Security settings should be inherited from profiles."
  }
}

run "private_repositories_fail_on_free" {
  command = plan

  variables {
    repositories = {
      private = {}
    }
  }

  expect_failures = [data.github_organization.this]
}

run "private_repositories_can_opt_out_on_free" {
  command = plan

  variables {
    repositories = {
      private = { settings = { secret_scanning = false, secret_scanning_push_protection = false } }
      public  = { settings = { is_private = false, secret_scanning = false, secret_scanning_push_protection = false } }
    }
  }

  assert {
    condition     = local.drop_secret_scanning == tolist(["private"])
    error_message = "Settings that only turn secret scanning off should be dropped for private repositories on Free, and kept for public ones."
  }
}

run "private_push_protection_alone_fails_on_free" {
  command = plan

  variables {
    repositories = {
      private = { settings = { secret_scanning = false } }
    }
  }

  expect_failures = [data.github_organization.this]
}
