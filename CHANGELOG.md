# Changelog

This project follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and [Semantic Versioning](https://semver.org/). Before 1.0, minor releases
can include breaking changes. See [versioning](README.md#versioning-and-stability)
and the migration steps under Changed or Removed.

## [Unreleased]

### Security

- Warn when validation or creation leaves temporary YAML behind. Check the
  reported paths and remove any leftover files, which may contain secrets.
- Pass template references as positional arguments even when they start
  with a dash.
- Terraform hides `lima_instance.config` and `config_overrides` in plan
  output. State and saved plans still contain the full YAML. Check previously
  shared output for exposed credentials.
- Changes to `host_ip` and `guest_ip` now trigger an edit. The provider
  verifies bindings before restart. Run `terraform plan` after upgrading to
  catch missed changes, especially from `0.0.0.0` to loopback.
- Builds now require Go 1.27.5+ and use `golang.org/x/net` v0.65.0. These
  upgrades address HTTP/2 advisories GO-2026-6603, GO-2026-6611,
  GO-2026-6612 and GO-2026-6617, and standard library advisories including
  GO-2026-6859, GO-2026-7038, GO-2026-7051 and GO-2026-7052.

## [0.1.2] - 2026-08-04

### Fixed

- `config_overrides` now preserves explicit `null` values during Lima's
  template merge. Both `mounts: null` and `mounts: []` clear inherited
  mounts. Affected configurations get a new `config_hash` on upgrade
  without replacing the VM. ([#12])

### Changed

- Clarified that typed `mounts` and `port_forwards` add to template entries.
  Setting `mounts = []` leaves inherited mounts in place. ([#12])

[#12]: https://github.com/guidoiaquinti/terraform-provider-lima/issues/12

## [0.1.1] - 2026-08-03

### Fixed

- Included the Registry manifest in the signed checksums. The Registry
  rejected v0.1.0 without this checksum. Use v0.1.1 or later.
- Generate release notes from merged pull requests to avoid duplicate
  entries and author email addresses.

## [0.1.0] - 2026-08-02

### Added

- `lima_instance` and `lima_disk` resources with import, VM configuration,
  provisioning, disk attachments, power control and deletion protection.
- `lima_instance`, `lima_instances`, `lima_disk` and `lima_host` data sources.
- Provider settings for the binary, Lima home, name prefix, timeout and
  environment.
- In-place changes to CPU, memory, mounts and port forwards, plus disk
  growth. Planning rejects disk shrinking.
- A minimum Lima version of 2.0 and a warning for newer, untested versions.

### Known limitations

- Changes to names, provisioning, base configuration, backend or architecture
  can [replace the VM](docs/resources/instance.md#update-versus-replacement).
- macOS `vz` testing is manual. Windows binaries are untested.

[Unreleased]: https://github.com/guidoiaquinti/terraform-provider-lima/compare/v0.1.2...HEAD
[0.1.2]: https://github.com/guidoiaquinti/terraform-provider-lima/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/guidoiaquinti/terraform-provider-lima/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/guidoiaquinti/terraform-provider-lima/releases/tag/v0.1.0
