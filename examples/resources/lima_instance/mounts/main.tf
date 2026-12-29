# Share host directories with the guest.

terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

resource "lima_instance" "dev" {
  name     = "project-dev"
  template = "template:ubuntu"

  mounts = [
    # Use abspath for a portable host path.
    {
      location    = abspath(path.module)
      mount_point = "/workspace"
      writable    = true
    },
    # The provider expands ~ on the host.
    {
      location    = "~/.cache/shared"
      mount_point = "/mnt/cache"
      writable    = false
    },
  ]
}

# Avoid guest system paths such as /etc and /usr. On macOS, set an
# explicit mount_point for /tmp, which resolves to /private/tmp.
# Mount changes restart a running VM. Template mounts still apply.
#
# To generate the list from a variable, use
# mounts = [for d in var.shared_dirs : { location = d, writable = true }]
