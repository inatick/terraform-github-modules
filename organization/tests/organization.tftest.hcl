mock_provider "github" {}

variables {
  org_name = "test-org"
  settings = {
    billing_email = "billing@example.com"
    company       = "Example Ltd"
  }
  teams = {
    engineering = {
      description = "Engineering"
      members     = ["alice", "bob"]
    }
    product = {
      members = ["charlie"]
    }
  }
}

run "settings_are_passed_through" {
  command = plan

  assert {
    condition     = github_organization_settings.this.billing_email == "billing@example.com" && github_organization_settings.this.company == "Example Ltd"
    error_message = "Organization settings should follow the input."
  }
}

run "pages_settings_are_independent" {
  command = plan

  variables {
    settings = {
      billing_email                    = "billing@example.com"
      members_can_create_pages         = false
      members_can_create_public_pages  = true
      members_can_create_private_pages = true
    }
  }

  assert {
    condition     = github_organization_settings.this.members_can_create_pages == false
    error_message = "members_can_create_pages should follow its own input, not members_can_create_public_pages."
  }

  assert {
    condition     = github_organization_settings.this.members_can_create_public_pages == true && github_organization_settings.this.members_can_create_private_pages == true
    error_message = "The public and private Pages settings should follow their inputs."
  }
}

run "teams_and_memberships_fan_out" {
  command = plan

  assert {
    condition     = length(github_team.this) == 2
    error_message = "One team should be created per teams entry."
  }

  assert {
    condition     = toset(keys(github_team_membership.this)) == toset(["engineering-alice", "engineering-bob", "product-charlie"])
    error_message = "One membership should be created per team member, keyed team-member."
  }

  assert {
    condition     = alltrue([for m in github_team_membership.this : m.role == "member"])
    error_message = "members should get the member role."
  }

  assert {
    condition     = github_team.this["product"].description == "A description of the team"
    error_message = "Teams without a description should get the default description."
  }
}

run "rejects_invalid_org_name" {
  command = plan

  variables {
    org_name = "bad org!"
  }

  expect_failures = [
    var.org_name,
  ]
}

run "org_lookup_is_summary_only" {
  command = plan

  assert {
    condition     = data.github_organization.this.summary_only == true
    error_message = "The organization lookup must use summary_only, so it doesn't read member emails."
  }
}

run "maintainers_get_the_maintainer_role" {
  command = plan

  variables {
    teams = {
      engineering = {
        members     = ["alice"]
        maintainers = ["bob"]
      }
    }
  }

  assert {
    condition     = toset(keys(github_team_membership.this)) == toset(["engineering-alice", "engineering-bob"])
    error_message = "Members and maintainers should share the team-member key."
  }

  assert {
    condition     = github_team_membership.this["engineering-alice"].role == "member" && github_team_membership.this["engineering-bob"].role == "maintainer"
    error_message = "members should get the member role and maintainers the maintainer role."
  }
}

run "rejects_member_and_maintainer" {
  command = plan

  variables {
    teams = {
      engineering = {
        members     = ["alice"]
        maintainers = ["alice"]
      }
    }
  }

  expect_failures = [
    var.teams,
  ]
}
