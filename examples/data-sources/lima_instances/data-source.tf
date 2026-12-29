# List all VMs in the active Lima home.

terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

data "lima_instances" "all" {}

# Filter the results with Terraform expressions.
output "running" {
  value = [for i in data.lima_instances.all.instances : i.name if i.status == "running"]
}

# Lima returns full names, including any prefix.
output "prefixed" {
  value = [
    for i in data.lima_instances.all.instances : i.name
    if startswith(i.name, "tf-")
  ]
}

# Only running VMs have live SSH endpoints.
output "ssh_endpoints" {
  value = {
    for i in data.lima_instances.all.instances :
    i.name => "${i.ssh_address}:${i.ssh_port}"
    if i.status == "running"
  }
}
