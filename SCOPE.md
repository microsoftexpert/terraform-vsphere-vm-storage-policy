# SCOPE.md — terraform-vsphere-vm-storage-policy

> Lightweight specification for a **standalone** module.
> Type: standalone · Domain: Storage · Keystone: `vsphere_vm_storage_policy.this`

## Design intent

Create and manage a single vSphere **VM storage policy** (Storage Policy-Based
Management / SPBM) whose placement is driven by **tag-based rules**. Each rule selects a
vSphere tag category and one or more tag names, and either includes or excludes datastores
carrying those tags. The policy's MOID/UUID (`id`) is then handed to a virtual machine's
`storage_policy_id` (e.g. `vsphere_virtual_machine` `disk.storage_policy_id`) so VMs land on
datastores that match the intended storage tier.

The module is deliberately thin: it renders exactly one resource, has **no force-new fields**
(name, description, and rules all update in place), and is **not taggable** — so it carries no
universal `tags` / `custom_attributes` tail.

## In scope

| Resource | Terraform type | Cardinality |
|---|---|---|
| VM storage policy (SPBM profile) | `vsphere_vm_storage_policy` | one (`this`) |
| Tag-based placement rules | `tag_rules { }` block | `dynamic` over `var.tag_rules` (map keyed by tag category; min 1) |

## Out of scope / consumed by reference

This module is **unusual for the library: it accepts no MOID (`*_id`) inputs**. It references
the following pre-existing vCenter objects **by name** (string) and never creates them.

| Object | How referenced | Source | Must pre-exist? |
|---|---|---|---|
| Tag category | `var.tag_rules` map key → `tag_category` (name string) | `terraform-vsphere-tag` | Yes |
| Tags | `var.tag_rules[*].tags` — list of tag **NAME** strings (not MOIDs) | `terraform-vsphere-tag` | Yes |
| Datastores | matched at runtime by the tags assigned to them in vCenter | pre-existing, tagged in vCenter | Yes (to have placement targets) |
| vCenter Server | provider connection | caller's `provider "vsphere"` block | Yes (no ESXi-direct support) |

> Contrast with the rest of the library, where parents are consumed as MOIDs. Here, tag
> categories and tags are referenced by name, and the policy creates the *rule*, not the tags.

## 🔑 Required vCenter Privileges

Minimum privilege set for the vCenter integration account managing this resource. Assign at the
**vCenter Server root** (these are global SPBM privileges). This is a **minimum starting set —
validate with vCenter's "Check Privileges" feature** and do not use the built-in Administrator
account.

- `StorageProfile.Update` — *Profile-driven storage › Profile-driven storage update* — create,
  modify, and delete the VM storage policy. **(Required.)**
- `StorageProfile.View` — *Profile-driven storage › Profile-driven storage view* — read the
  policy during `terraform plan` / `refresh`.

Referencing existing tag categories and tags **by name** relies on the default tag-read
visibility vCenter grants authenticated users; it needs no additional vSphere Tagging
privileges. Creating the tag categories/tags themselves is out of scope (see `terraform-vsphere-tag`).

## vSphere Prerequisites

- **vCenter Server is required.** Storage policies are not supported on standalone/direct ESXi
  hosts (provider requirement). `VSPHERE_SERVER` must point at vCenter, not an ESXi host.
- **Version:** the `vmware/vsphere` 2.x provider targets vSphere **7.0 and later**; use
  vCenter 7.0+ accordingly.
- **License:** no add-on license beyond vCenter Server is required for tag-based storage
  policies. (vSAN datastore policies require vSAN licensing; this module creates only tag-based
  rules.)
- **Pre-existing objects:** the tag category (map key) and every tag name in each rule must
  already exist in vCenter (create via `terraform-vsphere-tag`). Target datastores must be tagged
  accordingly for placement to resolve.
- **Terraform:** `>= 1.12.0`; provider `vmware/vsphere ~> 2.0` — **configured by the caller**
  (no provider block in this module).

## Emits

| Output | Type | Sensitive | Description | Consumed by |
|---|---|---|---|---|
| `id` | `string` (MOID/UUID) | no | Managed object ID of the storage policy. | VM `storage_policy_id` / `disk.storage_policy_id`; `vsphere_storage_policy` data source |
| `name` | `string` | no | Display name of the policy. | logging, cross-references |

## Provider gotchas

- **No force-new / immutable fields.** `name`, `description`, and `tag_rules` all update in
  place. The policy's identity is its **server-assigned UUID** (the `id` output), not its name —
  renaming does not destroy/recreate it.
- **`tag_rules` is required with a minimum of one rule** (provider `min_items = 1`). The module
  enforces ≥ 1 rule **and** ≥ 1 tag per rule via `validation {}`, so violations fail at `plan`,
  not `apply`.
- **`tag_rules[*].tags` are tag NAME strings, NOT `vsphere_tag` MOIDs.** This is the opposite of
  the library's universal `tags` convention (a list of MOIDs). Passing a MOID here produces a
  policy that matches nothing.
- **Not taggable.** The resource schema exposes no `tags` or `custom_attributes` arguments
  (confirmed in `schema.json`), so the universal tail is intentionally omitted.
- **Rules are keyed by tag category.** The module renders the ordered provider block from a
  `map` keyed by `tag_category`, giving each rule a stable identity — adding/removing a category
  yields a clean diff with no re-indexing. One rule per tag category (a map cannot hold
  duplicate keys).
- **Referenced tags must exist first.** The module does not create tag categories or tags; if a
  category/tag name is missing or misspelled, placement will not behave as intended.

---

*Casey's vSphere module library · standalone · v1.0.0 · last reviewed 2026-06-26*
*No `terraform apply` — plan-only; a human reviews and applies.*
