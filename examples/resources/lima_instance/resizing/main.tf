# Resize a VM in place.

terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

variable "cpus" {
  type        = number
  description = "Virtual CPUs. Changing this resizes the VM in place."
  default     = 2
}

variable "memory" {
  type        = string
  description = "Memory size. Changing this resizes the VM in place."
  default     = "4GiB"
}

resource "lima_instance" "dev" {
  name     = "resizable-dev"
  template = "template:ubuntu"

  cpus   = var.cpus
  memory = var.memory

  # The primary disk can grow only.
  disk = "50GiB"
}

# terraform apply -var cpus=4 -var memory=8GiB
#
# Resizing restarts a running VM and preserves its disk. Set start = false
# to leave it stopped. Equivalent sizes such as 8GiB and 8192MiB skip the edit.

output "resources" {
  value = {
    cpus   = lima_instance.dev.cpus
    memory = lima_instance.dev.memory
    disk   = lima_instance.dev.disk
    status = lima_instance.dev.status
  }
}
