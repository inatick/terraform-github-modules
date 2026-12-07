mock_provider "github" {}

variables {
  repository_name = "test-repo"
}

run "no_deploy_keys_by_default" {
  command = plan

  assert {
    condition     = length(github_repository_deploy_key.this) == 0
    error_message = "No deploy keys should be managed when deploy_keys is empty."
  }
}

run "deploy_keys_are_created" {
  command = plan

  variables {
    deploy_keys = {
      ci     = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl ci@example" }
      deploy = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFvb7xKNkPl0qkQ0v0hNZHkZp6pG6FqjYwF4Ue7cX2bD", read_only = false }
    }
  }

  assert {
    condition     = toset(keys(github_repository_deploy_key.this)) == toset(["ci", "deploy"])
    error_message = "Only the listed deploy keys should be managed."
  }

  assert {
    condition     = github_repository_deploy_key.this["ci"].title == "ci" && github_repository_deploy_key.this["ci"].repository == "test-repo" && github_repository_deploy_key.this["ci"].key == "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl ci@example"
    error_message = "A deploy key should use its map key as the title and be added to this repository."
  }

  assert {
    condition     = github_repository_deploy_key.this["ci"].read_only == true && github_repository_deploy_key.this["deploy"].read_only == false
    error_message = "Deploy keys should be read-only unless read_only = false."
  }

  assert {
    condition     = output.deploy_keys == { ci = true, deploy = false }
    error_message = "The deploy_keys output should show whether each key is read-only."
  }
}

run "null_deploy_key_is_ignored" {
  command = plan

  variables {
    deploy_keys = { kept = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl" }, removed = null }
  }

  assert {
    condition     = keys(github_repository_deploy_key.this) == ["kept"]
    error_message = "A null deploy key should not be managed."
  }
}

run "accepts_other_key_types" {
  command = plan

  variables {
    deploy_keys = {
      rsa   = { key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC7 rsa" }
      ecdsa = { key = "ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTY=" }
      sk    = { key = "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29t" }
    }
  }

  assert {
    condition     = length(github_repository_deploy_key.this) == 3
    error_message = "RSA, ECDSA and security key public keys should be accepted."
  }
}

run "rejects_a_key_without_its_type" {
  command = plan

  variables {
    deploy_keys = { ci = { key = "AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl" } }
  }

  expect_failures = [var.deploy_keys]
}

run "rejects_the_same_key_twice" {
  command = plan

  variables {
    deploy_keys = {
      one = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl first" }
      two = { key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl second" }
    }
  }

  expect_failures = [var.deploy_keys]
}
