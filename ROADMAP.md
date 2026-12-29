# Roadmap

## Priorities

1. **Provisioning drift and reruns.** Lima would need to report which
   scripts ran and support rerunning them. For now, changing `provisions`
   or `rerun_token` replaces the VM.
2. **Remote hosts over SSH.** The command adapter needs a secure transport
   and a clear permission model for remote execution.
3. **Snapshots.** Support depends on the VM backend and disk format. We
   need a way to flag unsupported combinations during planning.

## Later

- **Cloning.** Define how a clone depends on its source in Terraform.
- **Networks.** Coordinate concurrent changes to shared host networks.

## Known limitations

- Disk lookups enumerate all disks because `limactl disk list` takes no name.
- Terraform hides the full `config` and `config_overrides` diffs to protect
  credentials. Review YAML changes at the source.
- Use `ssh -F` with `ssh_config`. The provider omits `ssh_identity_file`.

## Out of scope

Guest commands, cluster orchestration and Docker or Kubernetes resources
belong in other tools or providers.

The provider uses the [public Lima CLI](docs/development/lima-cli-contract.md).
It never accesses Lima's internal files or packages, drives hypervisors or
SSH directly, or silently disables deletion protection. It uses structured
output wherever available.

## Done

See the [changelog](CHANGELOG.md) for releases. Implemented features include
in-place resizing, mount and port-forward reconciliation, data disks,
instance discovery, import and template checks, and per-operation timeouts.
