# Configure Lima with raw YAML.

terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

# Use yamlencode for options without a typed attribute.
resource "lima_instance" "custom" {
  name = "custom"

  config = yamlencode({
    base = ["template:ubuntu"]
    containerd = {
      system = false
      user   = false
    }
  })

  # Typed attributes override config.
  cpus = 2

  # Applied last. Maps merge by key, lists replace and null clears a key.
  config_overrides = yamlencode({
    nestedVirtualization = false
    ssh                  = { forwardAgent = true }
  })
}
