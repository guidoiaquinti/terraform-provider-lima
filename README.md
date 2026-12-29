# Terraform provider for Lima

[![test](https://github.com/guidoiaquinti/terraform-provider-lima/actions/workflows/test.yml/badge.svg)](https://github.com/guidoiaquinti/terraform-provider-lima/actions/workflows/test.yml)
[![acceptance](https://github.com/guidoiaquinti/terraform-provider-lima/actions/workflows/acceptance.yml/badge.svg)](https://github.com/guidoiaquinti/terraform-provider-lima/actions/workflows/acceptance.yml)
[![lint](https://github.com/guidoiaquinti/terraform-provider-lima/actions/workflows/lint.yml/badge.svg)](https://github.com/guidoiaquinti/terraform-provider-lima/actions/workflows/lint.yml)
[![security](https://github.com/guidoiaquinti/terraform-provider-lima/actions/workflows/security.yml/badge.svg)](https://github.com/guidoiaquinti/terraform-provider-lima/actions/workflows/security.yml)

Manage local [Lima](https://lima-vm.io/) VMs and data disks with Terraform
or OpenTofu. This unofficial provider runs `limactl` on the host where you
run Terraform.

## Prerequisites

- Terraform 1.0+ or OpenTofu 1.6+
- [Lima](https://lima-vm.io/docs/installation/) 2.0+ on macOS or Linux.
  Check `limactl --version` and `limactl info` before applying.

## Quick start

Save this as `main.tf` in an empty directory.

```hcl
terraform {
  required_providers {
    lima = {
      source  = "guidoiaquinti/lima"
      version = "~> 0.1.0"
    }
  }
}

provider "lima" {}

resource "lima_instance" "dev" {
  name     = "project-dev"
  template = "template:ubuntu"
  cpus     = 4
  memory   = "8GiB"
  disk     = "50GiB"
}

output "ssh" {
  value = "ssh -F ${lima_instance.dev.ssh_config} ${lima_instance.dev.hostname}"
}
```

```console
$ terraform init
$ terraform plan
$ terraform apply
$ terraform output -raw ssh
```

Run the printed SSH command to connect. Use `tofu` in place of `terraform`
for OpenTofu. When you're done, `terraform destroy` deletes the VM and its
primary disk.

See [provider settings](docs/index.md), [examples](examples/) and
[troubleshooting](docs/guides/troubleshooting.md).

## Versioning and stability

Before 1.0, minor releases can break configuration or state. Pin `~> 0.1.0`
to receive fixes below 0.2.0. The shorter `~> 0.1` allows any 0.x release
from 0.1 onward. Check the [changelog](CHANGELOG.md) for migration steps.
From 1.0, breaking changes require a major version bump.

## Supported Lima versions

The provider rejects Lima below 2.0 and warns above the latest tested
version (2.2.0).

## Supported host platforms

| Host | VM testing |
| --- | --- |
| Linux amd64 | QEMU in CI with Terraform and OpenTofu |
| Linux arm64 | Unit tests only |
| macOS arm64 | Local `vz` tests before release |
| macOS amd64 | Supported, no VM tests |
| Windows | Binaries available, untested |

See [CI coverage](CONTRIBUTING.md#continuous-integration).

## Supported resources

| Manage | Look up |
| --- | --- |
| [VM](docs/resources/instance.md) | [One VM](docs/data-sources/instance.md) or [all VMs](docs/data-sources/instances.md) |
| [Data disk](docs/resources/disk.md) | [Disk size, format and lock holder](docs/data-sources/disk.md) |
| — | [Host, backends and templates](docs/data-sources/host.md) |

### Update versus replacement

| Resource | Attributes | Effect |
| --- | --- | --- |
| `lima_instance` | `start`, `protect` | In place |
| `lima_instance` | `cpus`, `memory`, `disk`, `mounts`, `port_forwards`, `additional_disks` | In place, with downtime for running VMs |
| `lima_instance` | `name`, `provisions` | Replace |
| `lima_instance` | `template`, `config`, `config_overrides`, `vm_type`, `arch` | Replace when switching between two set values |
| `lima_disk` | `size` | In place while unlocked |
| `lima_disk` | `name`, `format` | Replace |

Both disk types can grow only. **Replacement deletes the original resource
and its data.** Review the plan before applying.

## Importing

Use the full Lima name, including any instance `name_prefix`.

```console
$ terraform import lima_instance.dev project-dev
$ terraform import lima_disk.data project-data
```

Match the configuration to the imported values and run `terraform plan`.
You can [adopt a template](docs/resources/instance.md#import) without
rebuilding the VM. Adding `provisions` replaces it.

## Limitations

- The provider manages local hosts only. Use SSH or forwarded host ports
  to connect. Stopped VMs retain their last known SSH endpoint.
- Refresh detects changes to declared mounts and port forwards. Lima
  doesn't report which provisioning scripts ran.
- Keep the Lima home and instance name [short enough for the SSH socket](docs/guides/troubleshooting.md#the-instance-name-is-too-long).

## Security considerations

- Many templates share your home directory. To disable all mounts, set
  `config_overrides = "mounts: null\n"`. See [configuration precedence](docs/resources/instance.md#configuration-precedence).
- Port forwards default to loopback. Setting `host_ip = "0.0.0.0"` can
  expose a service to other machines.
- Terraform hides `provisions[].script` in plan output. Provider versions
  through 0.1.2 can expose `config` and `config_overrides` in plans.
  Check the [changelog](CHANGELOG.md) for the redaction fix.
  **State and saved plans contain the full values.**
  Restrict access and use [encrypted remote state](https://developer.hashicorp.com/terraform/language/manage-sensitive-data).
- `ssh_config` contains a file path. The provider never reads private keys.

Report suspected vulnerabilities [privately](SECURITY.md).

## Contributing and development

[Contributing](CONTRIBUTING.md) · [CLI contract](docs/development/lima-cli-contract.md) · [Roadmap](ROADMAP.md) · [Code of Conduct](CODE_OF_CONDUCT.md)

## Licence

[Apache 2.0](LICENSE). Release archives include `THIRD-PARTY-NOTICES.md`.
