terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

# Read any existing Lima disk.
data "lima_disk" "data" {
  name = "project-data"
}

output "size" {
  value = data.lima_disk.data.size
}

output "guest_path" {
  value = data.lima_disk.data.mount_point
}

# A running VM locks the disk against resize and deletion.
output "can_be_modified" {
  value = data.lima_disk.data.in_use_by == null
}
