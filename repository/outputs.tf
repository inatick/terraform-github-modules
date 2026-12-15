output "repository_id" {
  description = "The ID of the repository"
  value       = github_repository.this.id
}

output "repository_name" {
  description = "The name of the repository"
  value       = github_repository.this.name
}

output "html_url" {
  description = "The URL of the repository on GitHub"
  value       = github_repository.this.html_url
}

output "ruleset_ids" {
  description = "Map of ruleset name to GitHub ruleset ID"
  value       = { for k, v in github_repository_ruleset.this : k => v.ruleset_id }
}

output "teams" {
  description = "Map of team (key of var.teams) to the permission it is granted"
  value       = { for k, v in github_team_repository.this : k => v.permission }
}

output "collaborators" {
  description = "Map of direct collaborator (key of var.collaborators) to the permission they are granted"
  value       = { for k, v in github_repository_collaborator.this : k => v.permission }
}

output "app_installations" {
  description = "Map of app installation (key of var.app_installations) to its installation ID"
  value       = { for k, v in github_app_installation_repository.this : k => v.installation_id }
}

output "deploy_keys" {
  description = "Map of deploy key title to whether it is read-only"
  value       = { for k, v in github_repository_deploy_key.this : k => v.read_only }
}

output "labels" {
  description = "Map of managed label name to its color"
  value       = { for k, v in github_issue_label.this : k => v.color }
}

output "milestones" {
  description = "Map of managed milestone title to its number"
  value       = { for k, v in github_repository_milestone.this : k => v.number }
}

output "environments" {
  description = "Names of the managed environments. Use these to add environment secrets and variables, so that the environment is created first."
  value       = [for e in github_repository_environment.this : e.environment]
}
