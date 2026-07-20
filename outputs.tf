output "id" {
 description = <<-EOT
 Managed object ID (MOID/UUID) of the VM storage policy.
 Pass to a VM's storage_policy_id for tag-based placement
 (e.g. vsphere_virtual_machine disk.storage_policy_id).
 EOT
 value = vsphere_vm_storage_policy.this.id
}

output "name" {
 description = "Display name of the VM storage policy."
 value = vsphere_vm_storage_policy.this.name
}
