# Attach a data disk to a VM.

terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

resource "lima_disk" "data" {
  name = "project-data"
  size = "50GiB"
}

resource "lima_instance" "dev" {
  name     = "project-dev"
  template = "template:ubuntu"

  # The reference ensures Terraform destroys the VM before the disk.
  additional_disks = [lima_disk.data.name]
}

# Stop the VM before increasing size. Lima cannot shrink disks.

output "guest_path" {
  # Default guest path: /mnt/lima-<name>.
  value = lima_disk.data.mount_point
}

output "in_use" {
  # A running VM locks the disk against resize and deletion.
  value = lima_disk.data.in_use_by
}
