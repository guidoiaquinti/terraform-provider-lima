# Provision a VM with Lima.

terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

resource "lima_instance" "dev" {
  name     = "provisioned-dev"
  template = "template:ubuntu"

  # Lima runs scripts in order at creation.
  provisions = [
    {
      mode        = "system"
      script      = file("${path.module}/bootstrap.sh")
      rerun_token = filesha256("${path.module}/bootstrap.sh")
    },
    {
      mode   = "user"
      script = <<-EOT
        #!/bin/bash
        set -euo pipefail
        mkdir -p "$HOME/.config"
        echo "provisioned by terraform" > "$HOME/.config/provisioned"
      EOT
    },
  ]
}

# Changing any provision replaces the VM. The file hash updates
# rerun_token when bootstrap.sh changes.
