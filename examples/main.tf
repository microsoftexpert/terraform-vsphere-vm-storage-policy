###############################################################################
# Example — tf_mod_vsphere_vm_storage_policy
#
# Demonstrates tag-based VM storage policies (SPBM). The provider is configured
# HERE, in the caller's root module — never inside the module itself.
#
# Auth: prefer environment variables and never hard-code credentials —
# VSPHERE_SERVER, VSPHERE_USER, VSPHERE_PASSWORD, VSPHERE_ALLOW_UNVERIFIED_SSL
#
# Prerequisite: the referenced tag categories and tag names (e.g. "storage-tier"
# / "gold") must already exist in vCenter. tag_rules selects tags BY NAME, not by
# MOID; create them up front (e.g. with tf_mod_vsphere_tag) before applying.
#
# Plan-only: review with `terraform init` + `terraform plan`. A human runs
# `terraform apply` after review — there is no `terraform apply` in this example.
###############################################################################

terraform {
 required_version = ">= 1.12.0"

 required_providers {
 vsphere = {
 source = "vmware/vsphere"
 version = "~> 2.0"
 }
 }
}

# Provider configuration is the CALLER's responsibility. Credentials are read from
# the environment (VSPHERE_SERVER / VSPHERE_USER / VSPHERE_PASSWORD) and are
# intentionally NOT defined as variables or hard-coded here.
provider "vsphere" {
 # allow_unverified_ssl must be false in production. For a lab with a self-signed
 # certificate, set the VSPHERE_ALLOW_UNVERIFIED_SSL environment variable rather
 # than putting it in code.
 #
 # Explicit (dev only) alternative — prefer the environment variables above:
 # vsphere_server = "vcenter.example.casey.internal"
 # user = "svc-terraform@vsphere.local"
 # password = var.vsphere_password # sensitive; supply out of band
}

# --- Minimal: a single inclusion rule -------------------------------------------
# Places VMs on datastores tagged "gold" within the "storage-tier" tag category.
module "storage_policy_gold" {
 source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

 name = "casey-gold-tier"
 description = "Place VMs on gold-tier datastores."

 tag_rules = {
 "storage-tier" = {
 tags = ["gold"]
 }
 }
}

# --- Realistic: multiple rules with an exclusion --------------------------------
# Requires datastores that are BOTH platinum tier AND replicated, while excluding
# any datastore flagged for decommissioning.
module "storage_policy_prod_platinum" {
 source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

 name = "casey-prod-platinum-replicated"
 description = "Production platinum, replicated datastores only; excludes decommissioning."

 tag_rules = {
 "storage-tier" = {
 tags = ["platinum"]
 }
 "replication" = {
 tags = ["replicated"]
 }
 "lifecycle" = {
 tags = ["decommissioning"]
 include_datastores_with_tags = false # exclude datastores tagged for decommissioning
 }
 }
}

# --- Typical wiring -------------------------------------------------------------
# The policy MOID/UUID feeds a VM's disk.storage_policy_id for tag-based placement.
output "gold_policy_id" {
 description = "MOID of the gold-tier storage policy."
 value = module.storage_policy_gold.id
}

output "prod_platinum_policy_id" {
 description = "MOID of the production platinum storage policy."
 value = module.storage_policy_prod_platinum.id
}
