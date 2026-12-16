# GitHub returns more fields for each collaborator than the checks use. The
# mocked provider needs every one, so the overrides fill them with placeholders.
mock_provider "github" {
  mock_resource "github_repository" {
    defaults = {
      full_name = "test-org/test-repo"
    }
  }
}

variables {
  repository_name = "test-repo"
}

run "not_read_by_default" {
  command = plan

  assert {
    condition     = length(data.github_collaborators.direct) == 0 && length(data.github_repository_teams.this) == 0
    error_message = "Collaborators and teams should only be read when detect_unmanaged_access is set."
  }
}

run "declared_access_passes" {
  command = apply

  variables {
    detect_unmanaged_access = true
    collaborators           = { OctoCat = "push" }
    teams                   = { "Core Team" = "maintain", platform = "admin" }
  }

  override_data {
    target = data.github_collaborators.direct[0]
    values = {
      collaborator = [{ login = "octocat", permission = "push", events_url = "", followers_url = "", following_url = "", gists_url = "", html_url = "", id = 1, organizations_url = "", received_events_url = "", repos_url = "", site_admin = false, starred_url = "", subscriptions_url = "", type = "User", url = "" }]
    }
  }

  override_data {
    target = data.github_repository_teams.this[0]
    values = {
      teams = [
        { name = "Core Team", slug = "core-team", permission = "maintain" },
        { name = "Platform", slug = "platform", permission = "admin" },
      ]
    }
  }

  assert {
    condition     = data.github_collaborators.direct[0].owner == "test-org" && data.github_collaborators.direct[0].affiliation == "direct"
    error_message = "Only direct collaborators of this repository should be read."
  }

  assert {
    condition     = length(local.unmanaged_collaborators) + length(local.unmanaged_teams) == 0
    error_message = "Access declared by login, team name or team slug, in any case, should not be reported."
  }
}

run "undeclared_access_warns" {
  command = apply

  variables {
    detect_unmanaged_access = true
    collaborators           = { octocat = "push", departed = null }
    teams                   = { platform = "admin" }
  }

  override_data {
    target = data.github_collaborators.direct[0]
    values = {
      collaborator = [
        { login = "octocat", permission = "push", events_url = "", followers_url = "", following_url = "", gists_url = "", html_url = "", id = 1, organizations_url = "", received_events_url = "", repos_url = "", site_admin = false, starred_url = "", subscriptions_url = "", type = "User", url = "" },
        { login = "hubot", permission = "admin", events_url = "", followers_url = "", following_url = "", gists_url = "", html_url = "", id = 1, organizations_url = "", received_events_url = "", repos_url = "", site_admin = false, starred_url = "", subscriptions_url = "", type = "User", url = "" },
        { login = "departed", permission = "pull", events_url = "", followers_url = "", following_url = "", gists_url = "", html_url = "", id = 1, organizations_url = "", received_events_url = "", repos_url = "", site_admin = false, starred_url = "", subscriptions_url = "", type = "User", url = "" },
      ]
    }
  }

  override_data {
    target = data.github_repository_teams.this[0]
    values = {
      teams = [
        { name = "Platform", slug = "platform", permission = "admin" },
        { name = "Contractors", slug = "contractors", permission = "push" },
      ]
    }
  }

  assert {
    condition     = local.unmanaged_collaborators == tolist(["departed (pull)", "hubot (admin)"])
    error_message = "Collaborators that aren't declared, or are declared null, should be reported with their permission."
  }

  assert {
    condition     = local.unmanaged_teams == tolist(["contractors (push)"])
    error_message = "Teams that aren't declared should be reported with their permission."
  }

  expect_failures = [check.unmanaged_collaborators, check.unmanaged_teams]
}
