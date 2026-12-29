# Forward guest ports to the host.

terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

provider "lima" {}

resource "lima_instance" "web" {
  name     = "local-web"
  template = "template:ubuntu"

  port_forwards = [
    {
      guest_port = 8080
      host_port  = 18080
      protocol   = "tcp"
    },
    {
      guest_port = 5432
      host_port  = 15432
      protocol   = "tcp"
    },
    # Binding all interfaces can expose port 19090 to other machines.
    {
      guest_port = 9090
      host_port  = 19090
      host_ip    = "0.0.0.0"
    },
  ]
}

# Use the host endpoint across Lima networking modes.
output "web_url" {
  value = "http://127.0.0.1:18080"
}
