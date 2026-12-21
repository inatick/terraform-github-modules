# The runs apply, so the mocked teams exist and detection can read them. With
# plan the checks would be known after apply.
mock_provider "github" {}

variables {
  org_name = "test-org"
  settings = { billing_email = "billing@example.com" }
  teams = {
    Engineering = {
      members     = ["alice", "Bob"]
      maintainers = ["lead"]
    }
  }
}

run "not_read_by_default" {
  command = plan

  assert {
    condition     = length(data.github_organization_teams.all) == 0 && length(data.github_team.managed) == 0 && length(data.github_organization.members) == 0
    error_message = "Teams and members should only be read when detect_unmanaged_access is set."
  }
}

run "members_need_known_members" {
  command = apply

  variables {
    detect_unmanaged_access = true
  }

  assert {
    condition     = length(data.github_organization.members) == 0 && length(data.github_team.managed) == 1
    error_message = "Teams should be read, but organization members only when known_members is set."
  }
}

run "declared_access_passes" {
  command = apply

  variables {
    detect_unmanaged_access = true
    known_members           = { admins = ["Owner"], members = ["loner"] }
  }

  override_data {
    target = data.github_organization_teams.all[0]
    values = {
      teams = [{ name = "engineering", slug = "engineering", description = "", id = 1, node_id = "", members = [], parent = {}, parent_team_id = "", parent_team_slug = "", privacy = "closed", repositories = [] }]
    }
  }

  override_data {
    target = data.github_team.managed["Engineering"]
    values = {
      members = ["alice", "bob", "lead"]
    }
  }

  override_data {
    target = data.github_organization.members[0]
    values = {
      users = [
        { login = "owner", role = "ADMIN" },
        { login = "loner", role = "MEMBER" },
        { login = "alice", role = "MEMBER" },
        { login = "bob", role = "MEMBER" },
        { login = "lead", role = "MEMBER" },
      ]
    }
  }

  assert {
    condition     = data.github_team.managed["Engineering"].membership_type == "immediate"
    error_message = "Only a team's immediate members should be compared, not its child teams'."
  }

  assert {
    condition     = length(concat(local.unmanaged_teams, local.unmanaged_team_members, local.unmanaged_members, local.changed_roles)) == 0
    error_message = "Teams, team members, known members and owners that are declared, in any case, should not be reported."
  }
}

run "undeclared_access_warns" {
  command = apply

  variables {
    detect_unmanaged_access = true
    known_members           = { admins = ["owner", "demoted"] }
  }

  override_data {
    target = data.github_organization_teams.all[0]
    values = {
      teams = [
        { name = "Engineering", slug = "engineering", description = "", id = 1, node_id = "", members = [], parent = {}, parent_team_id = "", parent_team_slug = "", privacy = "closed", repositories = [] },
        { name = "Contractors", slug = "contractors", description = "", id = 2, node_id = "", members = [], parent = {}, parent_team_id = "", parent_team_slug = "", privacy = "closed", repositories = [] },
      ]
    }
  }

  override_data {
    target = data.github_team.managed["Engineering"]
    values = {
      members = ["alice", "bob", "lead", "mallory"]
    }
  }

  override_data {
    target = data.github_organization.members[0]
    values = {
      users = [
        { login = "owner", role = "ADMIN" },
        { login = "demoted", role = "MEMBER" },
        { login = "alice", role = "ADMIN" },
        { login = "bob", role = "MEMBER" },
        { login = "lead", role = "MEMBER" },
        { login = "mallory", role = "MEMBER" },
        { login = "eve", role = "ADMIN" },
      ]
    }
  }

  assert {
    condition     = local.unmanaged_teams == tolist(["Contractors"])
    error_message = "Teams that teams doesn't declare should be reported."
  }

  assert {
    condition     = local.unmanaged_team_members == tolist(["mallory (Engineering)"])
    error_message = "Team members that teams doesn't list should be reported with their team."
  }

  assert {
    condition     = local.unmanaged_members == tolist(["eve (owner)", "mallory (member)"])
    error_message = "Organization members that nothing declares should be reported with their role."
  }

  assert {
    condition     = local.changed_roles == tolist(["alice (owner)", "demoted (member)"])
    error_message = "A team member made an owner, and a known admin who isn't an owner, should be reported."
  }

  expect_failures = [check.unmanaged_teams, check.unmanaged_team_members, check.unmanaged_members, check.changed_member_roles]
}

run "rejects_user_in_both_roles" {
  command = plan

  variables {
    known_members = { admins = ["alice"], members = ["alice"] }
  }

  expect_failures = [var.known_members]
}

run "member_check_can_be_turned_off" {
  command = plan

  variables {
    detect_unmanaged_access  = true
    detect_unmanaged_members = false
    known_members            = { admins = ["owner"] }
  }

  assert {
    condition     = length(data.github_organization.members) == 0
    error_message = "detect_unmanaged_members = false should skip reading organization members, which a GitHub App token can't do."
  }
}
