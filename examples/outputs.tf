output "repositories" {
  description = "Map of repository name to its ID, name, URL, ruleset IDs, team permissions, app installation IDs, label colors, milestone numbers and environment names"
  value       = module.repos.repositories
}

output "resolved" {
  description = "The effective configuration of each repository after merging profiles"
  value       = module.repos.resolved
}
