mock_provider "github" {}

override_data {
  target = data.github_organization.this
  values = {
    plan = "team"
  }
}

variables {
  owner = "test-org"

  repositories = {
    api      = { deploy_keys = { ci = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl" }, release = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFvb7xKNkPl0qkQ0v0hNZHkZp6pG6FqjYwF4Ue7cX2bD", read_only = false } } }
    web      = {}
    opts-out = { deploy_keys = { old = null } }
  }
}

run "deploy_keys_are_per_repository" {
  command = plan

  assert {
    condition     = output.resolved["api"].deploy_keys == { ci = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl", read_only = true }, release = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFvb7xKNkPl0qkQ0v0hNZHkZp6pG6FqjYwF4Ue7cX2bD", read_only = false } }
    error_message = "A repository's deploy keys should be resolved as given, read-only by default."
  }

  assert {
    condition     = output.resolved["web"].deploy_keys == {} && output.resolved["opts-out"].deploy_keys == {}
    error_message = "Repositories without deploy keys, or with only null ones, should get none."
  }

  assert {
    condition     = output.repositories["api"].deploy_keys == { ci = true, release = false }
    error_message = "Deploy keys should reach the repository module."
  }
}

run "rejects_a_key_shared_between_repositories" {
  command = plan

  variables {
    repositories = {
      api = { deploy_keys = { ci = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl api" } } }
      web = { deploy_keys = { ci = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl web" } } }
    }
  }

  expect_failures = [data.github_organization.this]
}
