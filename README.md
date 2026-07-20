# terraform-vsphere-vm-storage-policy

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12-7B42BC)
![Provider](https://img.shields.io/badge/vmware%2Fvsphere-~%3E%202.0-607078)
![Type](https://img.shields.io/badge/module-standalone-607078)
![Resources](https://img.shields.io/badge/resources-1-607078)
![Release](https://img.shields.io/badge/release-v1.0.0-607078)

Standalone module that creates a single vSphere **VM storage policy** (Storage
Policy-Based Management / SPBM) with **tag-based datastore placement rules**.

## Overview

> **Why it matters:** A VM storage policy turns datastore *tags* into a declarative placement
> contract — "put this VM on gold-tier, replicated datastores; keep it off anything flagged for
> decommissioning." This module renders exactly one `vsphere_vm_storage_policy`, validates that
> at least one usable rule is present, and emits the policy's MOID so a VM can reference it via
> `disk.storage_policy_id`. It has no force-new fields (everything updates in place) and is not
> itself taggable, so it carries no `tags` / `custom_attributes` tail.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## Family DAG — where this fits

> Render the source below via the Mermaid Chart MCP (validated `flowchart`). This module is
> highlighted in `#607078`. Its tag-based rule sets reference a tag category and tag names —
> **by name** — sourced from `terraform-vsphere-tag`; its `id` (policy MOID) flows **out** to a VM
> as `storage_policy_id` / `disk.storage_policy_id`.

```mermaid
graph LR
 tag["terraform-vsphere-tag<br/>tag category + tag names (by name)"]
 sp["terraform-vsphere-vm-storage-policy"]
 vm["terraform-vsphere-virtual-machine<br/>storage_policy_id / disk.storage_policy_id"]

 tag -->|tag_category + tag names| sp
 sp -->|id| vm

 style sp fill:#607078,color:#fff,stroke:#333,stroke-width:2px
```

---

## Resource shape — what this builds

> Keystone node in `#00A1E0`; the `tag_rules` block in `#607078`. This module wraps exactly one
> resource — `vsphere_vm_storage_policy.this` — whose `tag_rules {}` blocks are rendered
> dynamically over `var.tag_rules` (keyed by tag category), referencing categories and tags by
> name. Storage policies are not taggable, so there is no universal tail.

```mermaid
graph TD
 this["vsphere_vm_storage_policy.this<br/>(keystone — one storage policy)"]
 rules["tag_rules {}<br/>dynamic over var.tag_rules (keyed by category)<br/>tag_category + tags referenced by NAME"]
 note["no universal tail<br/>(storage policies are not taggable in the schema)"]

 this --> rules
 this -.-> note

 style this fill:#00A1E0,color:#fff,stroke:#333,stroke-width:2px
 style rules fill:#607078,color:#fff
 style note fill:#7d8c94,color:#fff
```

---

## 🔑 Required vCenter Privileges

Minimum privilege set for the vCenter integration account. Assign at the **vCenter Server root**
(these are global SPBM privileges). Treat this as a **minimum starting set — validate with
vCenter's "Check Privileges" feature** and never use the built-in Administrator account.

| Privilege ID | vCenter UI path | Why |
|---|---|---|
| `StorageProfile.Update` | Profile-driven storage › Profile-driven storage update | **Required.** Create, modify, and delete the storage policy. |
| `StorageProfile.View` | Profile-driven storage › Profile-driven storage view | Read the policy during `terraform plan` / `refresh`. |

Referencing existing tag categories and tags **by name** relies on the default tag-read
visibility vCenter grants authenticated users — no additional vSphere Tagging privileges are
needed. Creating the categories/tags themselves is out of scope (see `terraform-vsphere-tag`).

## vSphere Prerequisites

- **vCenter Server is required.** Storage policies are **not supported on standalone/direct ESXi
 hosts** (provider requirement). `VSPHERE_SERVER` must point at vCenter.
- **Version:** the `vmware/vsphere` 2.x provider targets vSphere **7.0 and later**; use
 vCenter 7.0+.
- **License:** no add-on license beyond vCenter Server for tag-based storage policies. (vSAN
 datastore policies require vSAN licensing; this module creates **only** tag-based rules.)
- **Pre-existing objects:** the tag category (the map key) and every tag name in each rule must
 already exist in vCenter — create them with `terraform-vsphere-tag`. Target datastores must be
 tagged accordingly for placement to resolve.
- **Terraform:** `>= 1.12.0`; provider `vmware/vsphere ~> 2.0`, **configured by the caller**
 (this module contains no `provider {}` block).

## Quick Start

The provider is configured in the **caller's** root module — never inside this module.
Credentials come from the environment (`VSPHERE_SERVER`, `VSPHERE_USER`, `VSPHERE_PASSWORD`,
`VSPHERE_ALLOW_UNVERIFIED_SSL`) and are never hard-coded or passed as module variables.

```hcl
terraform {
  required_version = ">= 1.12.0"
  required_providers {
    vsphere = {
      source  = "vmware/vsphere"
      version = "~> 2.0"
    }
  }
}

# Caller-owned. allow_unverified_ssl must be false in production; for a lab with a
# self-signed cert, set VSPHERE_ALLOW_UNVERIFIED_SSL in the environment, not in code.
provider "vsphere" {}

# Minimal: a single inclusion rule.
# Places VMs on datastores tagged "gold" within the "storage-tier" tag category.
module "storage_policy_gold" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-gold-tier"
  description = "Place VMs on gold-tier datastores."

  tag_rules = {
    "storage-tier" = {
      tags = ["gold"] # tag NAMES within the category — not MOIDs
      # include_datastores_with_tags defaults to true (include matching datastores)
    }
  }
}
```

**Multiple rules with an exclusion** — require datastores that are both platinum tier *and*
replicated, while excluding anything flagged for decommissioning:

```hcl
module "storage_policy_prod_platinum" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-prod-platinum-replicated"
  description = "Production platinum, replicated datastores only; excludes decommissioning."

  tag_rules = {
    "storage-tier" = { tags = ["platinum"] }
    "replication"  = { tags = ["replicated"] }
    "lifecycle" = {
      tags                         = ["decommissioning"]
      include_datastores_with_tags = false # exclude datastores tagged for decommissioning
    }
  }
}
```

> A full working example lives in [`examples/main.tf`](./examples/main.tf).


## 📚 Example Library

<details>
<summary><strong>1 · Minimal — single tag rule (place VMs on tagged datastores)</strong></summary>

```hcl
module "storage_policy_gold" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name = "casey-gold-storage"
  tag_rules = {
    "storage-tier" = {
      tags = ["gold"] # place VMs on datastores tagged tier=gold
    }
  }
}
```
</details>

<details>
<summary><strong>2 · With description</strong></summary>

```hcl
module "storage_policy_silver" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-silver-storage"
  description = "Standard-tier SSD datastores for non-critical workloads"

  tag_rules = {
    "storage-tier" = {
      tags = ["silver"]
    }
  }
}
```
</details>

<details>
<summary><strong>3 · Exclude datastores with a specific tag (include_datastores_with_tags = false)</strong></summary>

```hcl
module "storage_policy_no_archive" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-no-archive-storage"
  description = "Exclude cold/archive datastores — production VMs only"

  tag_rules = {
    "storage-tier" = {
      tags                         = ["archive", "cold"]
      include_datastores_with_tags = false # EXCLUDE datastores with these tags
    }
  }
}
```
</details>

<details>
<summary><strong>4 · Multiple tag rules (multiple categories must all match)</strong></summary>

```hcl
module "storage_policy_regulated" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-regulated-storage"
  description = "PII workloads: gold-tier AND encryption-enabled datastores"

  tag_rules = {
    "storage-tier" = {
      tags = ["gold"]
    }
    "encryption" = {
      tags = ["vSAN-encrypted", "vSphere-encrypted"]
    }
  }
}
```
</details>

<details>
<summary><strong>5 · Flash / SSD tier policy</strong></summary>

```hcl
module "storage_policy_flash" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-flash-storage"
  description = "All-flash datastores for latency-sensitive databases"

  tag_rules = {
    "media-type" = {
      tags = ["all-flash", "nvme"]
    }
  }
}
```
</details>

<details>
<summary><strong>6 · Per-datacenter or per-cluster datastore policy</strong></summary>

```hcl
module "storage_policy_dc_east" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-east-region-storage"
  description = "Pin VMs to datastores in the East datacenter"

  tag_rules = {
    "region" = {
      tags = ["us-east"]
    }
    "storage-tier" = {
      tags = ["gold", "silver"]
    }
  }
}
```
</details>

<details>
<summary><strong>7 · Dev / test — low-cost storage only</strong></summary>

```hcl
module "storage_policy_dev" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-dev-storage"
  description = "Dev/test: low-cost spinning disk datastores only"

  tag_rules = {
    "storage-tier" = {
      tags = ["bronze", "hdd"]
    }
  }
}
```
</details>

<details>
<summary><strong>8 · Compliance-tagged datastores for regulated workloads</strong></summary>

```hcl
module "storage_policy_compliance" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-fca-compliant-storage"
  description = "regulatory-regulated PII data: encrypted, audit-logged datastores only"

  tag_rules = {
    "compliance" = {
      tags = ["fca-approved"]
    }
    "encryption" = {
      tags = ["at-rest-encrypted"]
    }
    "audit-logging" = {
      tags = ["audit-enabled"]
    }
  }
}
```
</details>

<details>
<summary><strong>9 · Multiple policies for different workload tiers</strong></summary>

```hcl
locals {
  storage_policies = {
    gold   = { desc = "Mission-critical SSD", tier = ["gold"], encrypt = ["yes"] }
    silver = { desc = "Standard SSD", tier = ["silver"], encrypt = ["yes"] }
    bronze = { desc = "Bulk storage / dev", tier = ["bronze"], encrypt = ["no"] }
  }
}

module "storage_policies" {
  source   = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"
  for_each = local.storage_policies

  name        = "casey-${each.key}-storage"
  description = each.value.desc
  tag_rules = {
    "storage-tier" = { tags = each.value.tier }
    "encrypted"    = { tags = each.value.encrypt }
  }
}
```
</details>

<details>
<summary><strong>10 · vSAN-specific policy (vSAN tag categories)</strong></summary>

```hcl
module "storage_policy_vsan" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-vsan-primary"
  description = "vSAN primary datastore — FTT-1 RAID-1"

  tag_rules = {
    "vsan-cluster" = {
      tags = ["vsan-prod-01"]
    }
  }
}
```
</details>

<details>
<summary><strong>11 · Output policy ID for VM module wiring</strong></summary>

```hcl
module "storage_policy_gold" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name = "casey-gold-storage"
  tag_rules = {
    "storage-tier" = { tags = ["gold"] }
  }
}

output "gold_policy_id" {
  value = module.storage_policy_gold.id
  # Pass this ID to the vm_storage_policy_id input of terraform-vsphere-virtual-machine
}
```
</details>

<details>
<summary><strong>12 · DR site — replicated datastore policy</strong></summary>

```hcl
module "storage_policy_dr" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-dr-replicated-storage"
  description = "DR site: replicated datastores only"

  tag_rules = {
    "replication" = {
      tags = ["vrr-enabled", "srm-protected"]
    }
    "site" = {
      tags = ["dr-west"]
    }
  }
}
```
</details>

<details>
<summary><strong>13 · Rename an existing policy (name is mutable)</strong></summary>

```hcl
# name is mutable — changing it updates the policy in place (no destroy/recreate)
module "storage_policy_renamed" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-gold-storage-v2" # was "casey-gold-storage-v1"
  description = "Updated name; same tag rules"
  tag_rules = {
    "storage-tier" = { tags = ["gold"] }
  }
}
```
</details>

<details>
<summary><strong>14 · High-performance NVMe policy</strong></summary>

```hcl
module "storage_policy_nvme" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name        = "casey-nvme-latency"
  description = "Sub-millisecond latency NVMe-oF datastores for database VMs"

  tag_rules = {
    "media-type"   = { tags = ["nvme-of"] }
    "storage-tier" = { tags = ["platinum"] }
  }
}
```
</details>

<details>
<summary><strong>15 · End-to-end: storage policy → VM disk placement</strong></summary>

```hcl
module "storage_policy" {
  source = "git::https://github.com/microsoftexpert/terraform-vsphere-vm-storage-policy?ref=v1.0.0"

  name = "casey-gold-storage"
  tag_rules = {
    "storage-tier" = { tags = ["gold"] }
  }
}

# Pass the policy ID to the VM module so VM disks land on gold-tier datastores
module "db_vm" {
  source           = "git::https://github.com/microsoftexpert/terraform-vsphere-virtual-machine?ref=v1.0.0"
  name             = "db01"
  resource_pool_id = module.resource_pool.id
  datastore_id     = data.vsphere_datastore.prod.id

  vm_storage_policy_id = module.storage_policy.id # ← from storage policy module
  #... other VM variables
}
```
</details>

---

## Inputs

| Name | Type | Required | Default | Description |
|---|---|:---:|---|---|
| `name` | `string` | ✅ | — | Policy name as it appears in vCenter. Updatable in place (the policy is identified by its server-assigned UUID, not its name). Validated non-empty. |
| `description` | `string` | — | `null` | Optional free-text description. Updatable in place. |
| `tag_rules` | `map(object({...}))` | ✅ | — | Tag-based placement rules **keyed by tag category name**. At least one rule is required; each rule must list at least one tag. |

### `tag_rules` schema

The map **key is the vSphere tag category name** (rendered as `tag_category`); the value
configures one rule:

```hcl
tag_rules = map(object({
  tags                         = list(string)         # required; tag NAME strings within the category (>= 1)
  include_datastores_with_tags = optional(bool, true) # true -> place on datastores that HAVE the tags
  # false -> exclude those datastores
}))
```

| Field | Type | Required | Default | Description |
|---|---|:---:|---|---|
| *(map key)* | `string` | ✅ | — | The tag **category** to select tags from. One rule per category (map keys are unique). |
| `tags` | `list(string)` | ✅ | — | Tag **NAME** strings (e.g. `["gold"]`) — **not** `vsphere_tag` MOIDs. Must contain ≥ 1 entry. |
| `include_datastores_with_tags` | `bool` | — | `true` | `true` includes datastores carrying the tags; `false` excludes them. |

> **Validation (fails at `plan`, not `apply`):** `name` must be non-empty · `tag_rules` must
> contain ≥ 1 rule · every rule's `tags` list must contain ≥ 1 tag name.
>
> **Note:** This resource has **no universal tail** — `vsphere_vm_storage_policy` exposes no
> `tags` or `custom_attributes` arguments, so neither is accepted as an input.

## Outputs

| Name | Type | Sensitive | Description |
|---|---|:---:|---|
| `id` | `string` (MOID/UUID) | no | Managed object ID of the storage policy. Pass to a VM's `storage_policy_id` (e.g. `vsphere_virtual_machine` `disk.storage_policy_id`) for tag-based placement. |
| `name` | `string` | no | Display name of the storage policy. |

## Design Principles

| Principle / default | Default | Explicit opt-out / override | Rationale |
|---|---|---|---|
| Inclusive placement | `include_datastores_with_tags = true` | set `false` per rule to **exclude** matching datastores | Matches the provider default; the common case is "place on datastores that have this tag." |
| No invented description | `description = null` | provide a string | The module never fabricates metadata text. |
| Fail-closed: ≥ 1 rule | `validation {}` rejects an empty `tag_rules` | — (cannot opt out) | The provider mandates ≥ 1 rule; catch it at `plan`, not at `apply`. |
| Fail-closed: ≥ 1 tag/rule | `validation {}` rejects an empty `tags` list | — (cannot opt out) | A rule with no tags selects nothing and is almost always a mistake. |
| Non-empty name | `validation {}` rejects blank/whitespace `name` | — (cannot opt out) | A blank policy name is invalid in vCenter. |
| No universal tail | `tags` / `custom_attributes` are **absent** | — | The resource schema supports neither; bolting them on would not validate. |
| Caller-owned auth | no credential/connection variables | — | `vsphere_server`, `user`, `password`, `allow_unverified_ssl` live in the caller's provider block only. |

## Runbook

Plan-only. This module never runs `terraform apply` — a human reviews the plan and applies it.

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
# Review the plan against vCenter (caller supplies provider credentials via environment):
# terraform plan
# A human runs `terraform apply` after review. There is NO apply step in this module.
```

Pin the module by tag (`?ref=v1.0.0`) — never a branch.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `Error: tag_rules must contain at least one rule…` or `Each tag_rules entry must list at least one tag name…` | Empty `tag_rules`, or a rule with an empty `tags` list. | Add at least one rule, and at least one tag name per rule. The policy is meaningless otherwise. |
| Policy applies but VMs/placement match no datastores | A `tags` value was given as a **MOID** instead of a tag **name**, the tag/category does not exist, or no datastore carries the tag. | Use tag **name** strings (e.g. `"gold"`). Confirm the category (map key) and tags exist (`terraform-vsphere-tag`) and that datastores are tagged. |
| `… storage policies are not supported on direct ESXi hosts` / connection errors | `VSPHERE_SERVER` points at a standalone ESXi host. | Point the provider at **vCenter Server**, not an ESXi host. SPBM requires vCenter. |
| `Permission to perform this operation was denied` on create/update | Integration account lacks `StorageProfile.Update`. | Grant `StorageProfile.Update` (and `StorageProfile.View` for refresh) at the vCenter root; verify with "Check Privileges". |
| Unexpected destroy/recreate planned | Misread expectation — there are no force-new fields here. | `name`, `description`, and `tag_rules` all update in place. If a replace is shown, inspect for a provider upgrade or out-of-band deletion of the policy. |

## Related Docs

- [`SCOPE.md`](./SCOPE.md) — design contract for this module
- [`examples/main.tf`](./examples/main.tf) — full working example (minimal + multi-rule)
- Provider resource: [`vsphere_vm_storage_policy`](https://registry.terraform.io/providers/vmware/vsphere/latest/docs/resources/vm_storage_policy)
- Provider data source: [`vsphere_storage_policy`](https://registry.terraform.io/providers/vmware/vsphere/latest/docs/data-sources/storage_policy) (discover an existing policy UUID)
- Sibling module: `terraform-vsphere-tag` (creates the tag categories/tags referenced here)
- Consumer module: `terraform-vsphere-virtual-machine` (consumes `id` via `disk.storage_policy_id`)

*Tags describe the storage; the policy decides where the VM lands. Plan-only — a human applies.*
