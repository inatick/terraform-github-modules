output "repositories" {
  description = "Map of repository name to its ID, name, URL, ruleset IDs, team and collaborator permissions, app installation IDs, label colors, deploy keys (title to read-only), milestone numbers and environment names"
  value = {
    for k, m in module.repository : k => {
      id                = m.repository_id
      name              = m.repository_name
      html_url          = m.html_url
      ruleset_ids       = m.ruleset_ids
      teams             = m.teams
      collaborators     = m.collaborators
      app_installations = m.app_installations
      labels            = m.labels
      deploy_keys       = m.deploy_keys
      milestones        = m.milestones
      environments      = m.environments
    }
  }
}

output "resolved" {
  description = "The effective configuration of each repository after merging its profiles: description, profiles applied, settings (unset settings use the repository module defaults), rulesets, teams, collaborators, app installations, labels, deploy keys, milestones and environments"
  value       = local.resolved
}

output "skipped_rulesets" {
  description = "Repositories whose rulesets were dropped because on_unsupported_rulesets = \"skip\" and the organization is on GitHub Free"
  value       = local.skip_rulesets
}
