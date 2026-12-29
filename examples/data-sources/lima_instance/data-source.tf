terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

# Use the full Lima name, including any prefix.
data "lima_instance" "default" {
  name = "default"
}

output "default_status" {
  value = data.lima_instance.default.status
}

output "default_resources" {
  value = {
    cpus   = data.lima_instance.default.cpus
    memory = data.lima_instance.default.memory
    disk   = data.lima_instance.default.disk
    arch   = data.lima_instance.default.arch
  }
}

# Stopped VMs report the last known SSH endpoint.
output "default_ssh" {
  value = "ssh -F ${data.lima_instance.default.ssh_config} ${data.lima_instance.default.hostname}"
}
