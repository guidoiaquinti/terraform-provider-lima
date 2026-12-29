# Prepare an image without booting the VM.

terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

# Set start = true later to boot the same VM.
resource "lima_instance" "image_builder" {
  name     = "image-builder"
  template = "template:ubuntu"
  start    = false
}

output "status" {
  value = lima_instance.image_builder.status
}
