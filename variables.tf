variable "name" {
 description = <<-EOT
 Name of the VM storage policy (SPBM profile) as it appears in vCenter.
 Updatable in place — the policy is identified by its server-assigned UUID, not its name.
 EOT
 type = string

 validation {
 condition = length(trimspace(var.name)) > 0
 error_message = "name must be a non-empty string."
 }
}

variable "description" {
 description = <<-EOT
 Optional free-text description of the storage policy.
 Default: null (no description). Updatable in place.
 EOT
 type = string
 default = null
}

variable "tag_rules" {
 description = <<-EOT
 Tag-based datastore placement rules for this storage policy, keyed by tag category name.
 The map key IS the vSphere tag category to select tags from; the value configures the rule.
 At least one rule is required — the provider mandates a minimum of one tag rule per policy.

 tag_rules = {
 "<tag_category_name>" = {
 tags = list(string) # required; tag NAMES within the category to match (>= 1)
 include_datastores_with_tags = optional(bool, true)
 # default: true -> place VMs on datastores that HAVE the matching tags
 # set false -> exclude those datastores (place on datastores WITHOUT the tags)
 }
 }

 Notes:
 - `tags` here are tag NAME strings (e.g. "gold"), not vsphere_tag MOIDs.
 - This resource is not itself taggable: the provider schema exposes no `tags` or
 `custom_attributes` arguments on vsphere_vm_storage_policy, so there is no universal tail.
 EOT
 type = map(object({
 tags = list(string)
 include_datastores_with_tags = optional(bool, true)
 }))

 validation {
 condition = length(var.tag_rules) > 0
 error_message = "tag_rules must contain at least one rule; vsphere_vm_storage_policy requires a minimum of one tag rule."
 }

 validation {
 condition = alltrue([for category, rule in var.tag_rules: length(rule.tags) > 0])
 error_message = "Each tag_rules entry must list at least one tag name in its tags list."
 }
}
