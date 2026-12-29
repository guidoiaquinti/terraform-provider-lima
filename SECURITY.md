# Security policy

## Reporting a vulnerability

Report suspected vulnerabilities privately through a
[GitHub security advisory](https://github.com/guidoiaquinti/terraform-provider-lima/security/advisories/new)
or by email to the maintainers. Include the provider and Lima versions, host
platform and a minimal reproducer. **Remove credentials before sharing.**

This unofficial provider has its own security process, independent of Lima
and HashiCorp.

## What is in scope

- **Command execution.** The provider passes separate arguments to
  `exec.CommandContext`. Report any way to inject arguments or change the
  executable through resource attributes.
- **Temporary files.** Generated YAML uses exclusive creation and mode
  `0600`. Report unsafe permissions, symlink handling or failed cleanup.
- **Disclosure.** Report secrets from `config`, `config_overrides`,
  `provisions[].script` or environment variables appearing in logs,
  diagnostics or human-readable plans. YAML errors should omit source excerpts.
- **SSH keys.** `ssh_config` stores a path. Report any private key material
  the provider reads or copies into state.

## What is not in scope

- Issues in [Lima](https://github.com/lima-vm/lima/security), Terraform or
  OpenTofu. If the same issue occurs with `limactl` alone, report it to Lima.
- Expected state contents, including host paths, connection details,
  configuration hashes and sensitive inputs. Protect [state and saved plans](https://developer.hashicorp.com/terraform/language/manage-sensitive-data).
- Attacks requiring control of the host running `terraform apply`.

## Supported versions

Only the latest released minor receives fixes. Before 1.0, fixes ship from
`main` in the next release without backports.
