# tf_mod_vsphere_vm_storage_policy
#
# Creates a single vSphere VM storage policy (SPBM, tag-based datastore placement).
# Storage policies require vCenter Server; they are not supported on direct ESXi hosts.
#
# Keystone resource: vsphere_vm_storage_policy.this
# No force-new fields — name, description, and tag_rules all update in place (the policy is
# identified by its server-assigned UUID, exposed as the `id` output).
# Not taggable: the provider schema exposes no `tags` or `custom_attributes` arguments on this
# resource, so the universal tail is intentionally omitted.

resource "vsphere_vm_storage_policy" "this" {
 name = var.name
 description = var.description

 # tag_rules is a required, ordered block (provider min_items = 1). It is rendered from a map
 # keyed by tag category so each rule keeps a stable identity and the plan diff stays clean when
 # rules are added or removed. The map key supplies tag_category.
 dynamic "tag_rules" {
 for_each = var.tag_rules
 content {
 tag_category = tag_rules.key
 tags = tag_rules.value.tags
 include_datastores_with_tags = tag_rules.value.include_datastores_with_tags
 }
 }
}
