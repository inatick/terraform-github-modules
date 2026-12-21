# Organization membership (manage_members). Plans only: the roles and usernames
# are known at plan.
mock_provider "github" {}

variables {
  org_name = "test-org"
  settings = { billing_email = "billing@example.com" }
  teams = {
    Engineering = {
      members     = ["alice", "Bob"]
      maintainers = ["lead", "owner"]
    }
    Ops = {
      members = ["bob", "carol"]
    }
  }
  known_members = {
    admins  = ["Owner", "founder"]
    members = ["auditor"]
  }
}

run "not_managed_by_default" {
  command = plan

  assert {
    condition     = length(github_membership.this) == 0
    error_message = "Organization membership should only be managed when manage_members is set."
  }
}

run "manages_owners_members_and_team_members" {
  command = plan

  variables {
    manage_members = true
  }

  assert {
    condition     = toset(keys(github_membership.this)) == toset(["owner", "founder", "auditor", "alice", "bob", "lead", "carol"])
    error_message = "Every owner, known member and team member or maintainer should be managed once, keyed by lower-case login."
  }

  assert {
    condition     = github_membership.this["owner"].role == "admin" && github_membership.this["founder"].role == "admin"
    error_message = "known_members.admins should be owners, even when they're also team maintainers."
  }

  assert {
    condition     = alltrue([for k in ["auditor", "alice", "bob", "lead", "carol"] : github_membership.this[k].role == "member"])
    error_message = "Known members, team members and team maintainers who aren't admins should be members."
  }

  assert {
    condition     = github_membership.this["owner"].username == "Owner" && github_membership.this["bob"].username == "Bob"
    error_message = "A login listed more than once should keep the case it's first listed in."
  }
}

run "needs_known_members" {
  command = plan

  variables {
    manage_members = true
    known_members  = null
  }

  expect_failures = [github_membership.this]
}

run "rejects_too_few_owners" {
  command = plan

  variables {
    manage_members = true
    min_admins     = 3
  }

  expect_failures = [github_membership.this]
}

run "duplicate_owners_count_once" {
  command = plan

  variables {
    manage_members = true
    min_admins     = 2
    known_members  = { admins = ["owner", "OWNER"] }
  }

  expect_failures = [github_membership.this]
}

run "rejects_zero_min_admins" {
  command = plan

  variables {
    min_admins = 0
  }

  expect_failures = [var.min_admins]
}
