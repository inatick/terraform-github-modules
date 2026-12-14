mock_provider "github" {}

override_data {
  target = data.github_organization.this
  values = {
    plan = "team"
  }
}

variables {
  owner            = "test-org"
  default_profiles = ["deployable"]

  profiles = {
    deployable = {
      environments = {
        staging    = {}
        production = { branch_patterns = ["main"] }
      }
    }
    no-environments = {
      settings = { has_wiki = true }
    }
  }

  repositories = {
    inherits = { profiles = ["no-environments"] }
    own      = { environments = { production = { tag_patterns = ["v*"] }, docs = {} } }
    opts-out = { environments = { staging = null } }
  }
}

run "environments_merge_by_name" {
  command = plan

  assert {
    condition     = output.repositories["inherits"].environments == ["production", "staging"]
    error_message = "Environments should be inherited from default profiles, and a profile without environments must not reset them."
  }

  assert {
    condition     = output.repositories["own"].environments == ["docs", "production", "staging"]
    error_message = "A repository's own environments should add to its profiles'."
  }

  assert {
    condition = (
      output.resolved["own"].environments["production"].tag_patterns == toset(["v*"]) &&
      length(output.resolved["own"].environments["production"].branch_patterns) == 0
    )
    error_message = "An environment should be replaced as a whole, including its patterns."
  }

  assert {
    condition     = output.repositories["opts-out"].environments == ["production"]
    error_message = "A null environment should remove the inherited one."
  }
}

run "private_environments_fail_on_free" {
  command = plan

  override_data {
    target = data.github_organization.this
    values = { plan = "free" }
  }

  expect_failures = [data.github_organization.this]
}

run "public_environments_with_rules_plan_on_free" {
  command = plan

  override_data {
    target = data.github_organization.this
    values = { plan = "free" }
  }

  variables {
    repositories = {
      public = { settings = { is_private = false }, environments = { production = { can_admins_bypass = false, wait_timer = 5, reviewers = { users = [1] } } } }
    }
  }

  assert {
    condition     = output.resolved["public"].environments["production"].can_admins_bypass == false
    error_message = "Public repositories can use every environment rule on GitHub Free."
  }
}

run "private_reviewers_fail_on_team" {
  command = plan

  variables {
    repositories = { private = { environments = { production = { reviewers = { users = [1] } } } } }
  }

  expect_failures = [data.github_organization.this]
}

run "private_wait_timer_fails_on_team" {
  command = plan

  variables {
    repositories = { private = { environments = { production = { wait_timer = 5 } } } }
  }

  expect_failures = [data.github_organization.this]
}

# The provider would drop this one without an error.
run "private_admin_bypass_rule_fails_on_team" {
  command = plan

  variables {
    repositories = { private = { environments = { production = { can_admins_bypass = false } } } }
  }

  expect_failures = [data.github_organization.this]
}

run "private_rules_plan_on_enterprise" {
  command = plan

  override_data {
    target = data.github_organization.this
    values = { plan = "enterprise" }
  }

  variables {
    team_ids     = { platform = "101" }
    repositories = { private = { environments = { production = { can_admins_bypass = false, reviewers = { teams = ["platform"] } } } } }
  }

  assert {
    condition     = output.repositories["private"].environments == ["production", "staging"]
    error_message = "Private repositories can use every environment rule on GitHub Enterprise."
  }
}
