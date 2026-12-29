---
page_title: "Troubleshooting"
subcategory: "Guides"
description: |-
  Resolve common provider and Lima errors.
---
<!-- Generated from templates/guides/troubleshooting.md.tmpl with make docs. -->

# Troubleshooting

Run `limactl --version`, `limactl info` and `limactl list` on the Terraform
host. Use the same binary and `LIMA_HOME` as the provider.

## Unsupported Lima version

Install Lima 2.0 or newer. Versions above the tested range produce a warning.

## Unable to locate the limactl executable

Install Lima on the execution host. Put `limactl` on `PATH`, set
`LIMA_PROVIDER_BINARY`, or specify the path directly.

```hcl
provider "lima" {
  binary = "/opt/homebrew/bin/limactl"
}
```

## Unable to determine the Lima version

Run the configured executable with `--version`. Check that it reports
`limactl version X.Y.Z` and that the Terraform user can execute it.

## An instance already exists

To manage the existing VM, [import it](../resources/instance.md#import)
using its full name, including any `name_prefix`. Otherwise choose a new name.

```console
$ terraform import lima_instance.dev project-dev
$ terraform plan
```

## Unable to delete a protected instance

Set `protect = false` and apply before destroying the instance. You can also
run `limactl unprotect <name>` directly.

## A disk is in use

Check `limactl disk list` for the running VM holding the lock. Stop that
VM with `start = false` and apply, or use `limactl stop <name>`. Then resize
or delete the disk. Forcing a live lock open with `limactl disk unlock`
risks data corruption.

## A disk cannot be shrunk

Lima supports growth only. Create a smaller disk and migrate the data.

## The instance name is too long

Lima's SSH socket path must fit in 104 bytes. The provider checks
`len(LIMA_HOME) + len(instance_name) + 27 < 104`. Shorten the name or prefix,
or choose a shorter home path. Changing homes changes which VMs Lima sees.

## Port forwards or mounts appear to do nothing

Remove `plain: true` from `config` or `config_overrides` to enable mounts
and forwarding. Check for a degraded start or guest agent errors in the logs.

To remove inherited entries, see [configuration precedence](../resources/instance.md#configuration-precedence).

## Unable to verify port forwards

The provider leaves the VM stopped if the edited configuration cannot be
verified. Inspect the resolved forwards before restarting.

```console
$ limactl list --format json --all-fields project-dev | jq '.config.portForwards'
```

Check `hostIP` carefully. `0.0.0.0` binds all IPv4 interfaces. Use
`127.0.0.1` for local access. If the bindings changed after restart, the VM
may already be running. Review the current bind and run `terraform plan`.

## A resize restarted my instance

Lima edits stopped VMs only. Changes to sizing, mounts, forwards or disk
attachments can cause brief downtime. A failed edit leaves the VM stopped.
If the edit succeeded but restart failed, the new settings are in state.
Inspect the boot logs, then retry `terraform apply`.

## Provisioning did not re-run

Scripts run at creation. Changing `provisions` or `rerun_token` replaces
the VM. Lima doesn't report which scripts ran.

## Several instances fail when created at once

On older builds, concurrent first creates can race while generating the
shared SSH key. If the error names `_config/user`, check `limactl list`
before importing anything. Upgrade to a build that serialises initial setup.

## Guest IP addresses are not available

Use `ssh_address` and `ssh_port` or configure a port forward. Stopped VMs
retain their last known SSH endpoint.

## Remote hosts

The provider manages local Lima instances only. Run Terraform on the Lima
host.

## Leftover VMs after an interrupted test run

Follow the [acceptance test cleanup instructions](https://github.com/guidoiaquinti/terraform-provider-lima/blob/main/CONTRIBUTING.md#recovering-from-an-interrupted-run).
Check the target directory before sweeping. Cleanup removes all VMs and
disks in that test home.

## Getting more detail

Use `TF_LOG=DEBUG terraform apply` to trace an operation. Review the plan
before confirming. Logs can include paths, configuration metadata and
Lima errors. Remove sensitive details before sharing.

## Still stuck

- [Ask a question](https://github.com/guidoiaquinti/terraform-provider-lima/discussions/categories/q-a).
- [Report a provider bug](https://github.com/guidoiaquinti/terraform-provider-lima/issues/new/choose)
  with versions, host platform and a minimal reproducer.
- [Report a Lima issue](https://github.com/lima-vm/lima/issues) if it also
  occurs with `limactl` alone.
- [Report a vulnerability privately](https://github.com/guidoiaquinti/terraform-provider-lima/security/advisories/new).
