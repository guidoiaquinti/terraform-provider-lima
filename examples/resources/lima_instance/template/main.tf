# Choose a backend for the Docker template.

terraform {
  # The lifecycle precondition requires Terraform 1.2+.
  required_version = ">= 1.2.0"

  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

data "lima_host" "current" {}

resource "lima_instance" "docker" {
  name     = "docker-dev"
  template = "template:docker"

  vm_type = contains(data.lima_host.current.vm_types, "vz") ? "vz" : "qemu"

  cpus   = 4
  memory = "8GiB"

  lifecycle {
    precondition {
      condition     = contains(data.lima_host.current.templates, "docker")
      error_message = "This Lima installation does not provide the docker template."
    }
  }
}
