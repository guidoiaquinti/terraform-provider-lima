terraform {
  required_providers {
    lima = {
      source = "guidoiaquinti/lima"
    }
  }
}

# All settings are optional. By default, the provider finds limactl on PATH.
provider "lima" {}

# Use provider = lima.isolated for a separate Lima home.
provider "lima" {
  alias = "isolated"

  # Environment default: LIMA_PROVIDER_BINARY.
  binary = "/opt/homebrew/bin/limactl"

  # Keep LIMA_HOME short to leave room for Lima’s socket paths.
  home = "~/.lima-terraform"

  # With LIMA_PROVIDER_NAME_PREFIX=tf-, dev becomes tf-dev.
  name_prefix = "tf-"

  # Environment default: LIMA_PROVIDER_DEFAULT_TIMEOUT.
  default_timeout = "30m"

  # Override inherited variables for every limactl command.
  environment = {
    LIMA_INSTANCE = "unused-by-the-provider"
  }
}
