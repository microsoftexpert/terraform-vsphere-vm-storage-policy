terraform {
 required_version = ">= 1.12.0"

 required_providers {
 vsphere = {
 source = "vmware/vsphere"
 version = "~> 2.0"
 }
 }
}
