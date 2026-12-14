mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "no_environments_by_default" {
  command = plan

  assert {
    condition     = length(github_repository_environment.this) == 0 && length(github_repository_environment_deployment_policy.this) == 0
    error_message = "No environments should be managed when environments is empty."
  }
}

run "an_empty_environment_has_no_rules" {
  command = plan

  variables {
    environments = { staging = {} }
  }

  assert {
    condition = (
      github_repository_environment.this["staging"].repository == "test-repo" &&
      github_repository_environment.this["staging"].environment == "staging" &&
      github_repository_environment.this["staging"].wait_timer == 0 &&
      github_repository_environment.this["staging"].can_admins_bypass == true &&
      github_repository_environment.this["staging"].prevent_self_review == false
    )
    error_message = "An environment should be named after its key and use GitHub's defaults."
  }

  assert {
    condition = (
      length(github_repository_environment.this["staging"].reviewers) == 0 &&
      length(github_repository_environment.this["staging"].deployment_branch_policy) == 0 &&
      length(github_repository_environment_deployment_policy.this) == 0
    )
    error_message = "An environment without reviewers or patterns should have neither block."
  }

  assert {
    condition     = output.environments == ["staging"]
    error_message = "The environments output should list the environment names."
  }
}

run "rules_follow_inputs" {
  command = plan

  variables {
    team_ids = { platform = "101" }
    environments = {
      production = {
        wait_timer          = 10
        can_admins_bypass   = false
        prevent_self_review = true
        reviewers           = { teams = ["platform", "202"], users = [583231] }
        branch_patterns     = ["main", "release/*"]
        tag_patterns        = ["v*"]
      }
    }
  }

  assert {
    condition = (
      github_repository_environment.this["production"].wait_timer == 10 &&
      github_repository_environment.this["production"].can_admins_bypass == false &&
      github_repository_environment.this["production"].prevent_self_review == true
    )
    error_message = "Environment rules should follow the inputs."
  }

  assert {
    condition = (
      toset(github_repository_environment.this["production"].reviewers[0].teams) == toset([101, 202]) &&
      toset(github_repository_environment.this["production"].reviewers[0].users) == toset([583231])
    )
    error_message = "Team reviewers should be looked up in team_ids, or used as IDs."
  }

  assert {
    condition = (
      github_repository_environment.this["production"].deployment_branch_policy[0].custom_branch_policies == true &&
      github_repository_environment.this["production"].deployment_branch_policy[0].protected_branches == false
    )
    error_message = "Patterns should limit deployments to selected branches and tags."
  }

  assert {
    condition     = keys(github_repository_environment_deployment_policy.this) == ["production:branch:main", "production:branch:release/*", "production:tag:v*"]
    error_message = "There should be one deployment policy per pattern."
  }

  assert {
    condition = (
      github_repository_environment_deployment_policy.this["production:branch:release/*"].branch_pattern == "release/*" &&
      github_repository_environment_deployment_policy.this["production:branch:release/*"].tag_pattern == null &&
      github_repository_environment_deployment_policy.this["production:tag:v*"].tag_pattern == "v*" &&
      github_repository_environment_deployment_policy.this["production:tag:v*"].branch_pattern == null &&
      github_repository_environment_deployment_policy.this["production:tag:v*"].environment == "production"
    )
    error_message = "Each deployment policy should set only its own kind of pattern."
  }
}

run "the_same_pattern_for_branches_and_tags" {
  command = plan

  variables {
    environments = {
      one = { branch_patterns = ["v*"], tag_patterns = ["v*"] }
      two = { branch_patterns = ["v*"] }
    }
  }

  assert {
    condition     = length(github_repository_environment_deployment_policy.this) == 3
    error_message = "A pattern can be used for branches, tags and several environments."
  }
}

run "null_environment_is_ignored" {
  command = plan

  variables {
    environments = { kept = {}, removed = null }
  }

  assert {
    condition     = keys(github_repository_environment.this) == ["kept"]
    error_message = "A null environment should not be managed."
  }
}

run "rejects_a_team_slug_as_reviewer" {
  command = plan

  variables {
    team_ids     = { platform = "101" }
    environments = { production = { reviewers = { teams = ["security"] } } }
  }

  expect_failures = [github_repository_environment.this]
}

run "rejects_too_many_reviewers" {
  command = plan

  variables {
    environments = { production = { reviewers = { teams = ["1", "2", "3"], users = [1, 2, 3, 4] } } }
  }

  expect_failures = [var.environments]
}

run "rejects_prevent_self_review_without_reviewers" {
  command = plan

  variables {
    environments = { production = { prevent_self_review = true } }
  }

  expect_failures = [var.environments]
}

run "rejects_a_wait_timer_over_30_days" {
  command = plan

  variables {
    environments = { production = { wait_timer = 43201 } }
  }

  expect_failures = [var.environments]
}

run "rejects_names_that_differ_only_in_case" {
  command = plan

  variables {
    environments = { production = {}, Production = {} }
  }

  expect_failures = [var.environments]
}

run "rejects_a_full_ref_as_pattern" {
  command = plan

  variables {
    environments = { production = { branch_patterns = ["refs/heads/main"] } }
  }

  expect_failures = [var.environments]
}
