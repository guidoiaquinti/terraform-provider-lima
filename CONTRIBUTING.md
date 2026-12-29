# Contributing

See the [README](README.md) to use the provider. Contributors agree to the
[Code of Conduct](CODE_OF_CONDUCT.md).

## Help and bug reports

| Topic | Where to go |
| --- | --- |
| Questions and configuration help | [Discussions](https://github.com/guidoiaquinti/terraform-provider-lima/discussions/categories/q-a) |
| Reproducible provider defect | [Bug report](https://github.com/guidoiaquinti/terraform-provider-lima/issues/new?template=bug_report.yml) |
| Missing capability | Check the [roadmap](ROADMAP.md), then [request a feature](https://github.com/guidoiaquinti/terraform-provider-lima/issues/new?template=feature_request.yml) |
| Suspected vulnerability | [Report privately](SECURITY.md) |
| Failure with the equivalent `limactl` command | [Lima issues](https://github.com/lima-vm/lima/issues) |

For bug reports, include the result of running the equivalent `limactl`
command directly. Remove secrets from configuration, logs and errors.

## Scope of pull requests

Discuss significant features before implementation. Bug fixes with regression
tests, documentation corrections, additional tests and verified CLI contract
updates are welcome without prior discussion.

## Use of AI

Disclose AI assistance in issues and pull requests, including for tests and
documentation. Name the tool and flag anything you haven't verified yourself,
especially CLI behaviour and tests you haven't seen fail before the fix.
You can omit prompts. Undisclosed, unverified work may be closed without review.

## Getting set up

Use Go 1.27.5+ and Make. Install [Lima](https://lima-vm.io/docs/installation/)
2.0+ for CLI and acceptance tests, and Terraform 1.0+ or OpenTofu 1.6+ to
try a configuration.

```console
$ git clone https://github.com/guidoiaquinti/terraform-provider-lima
$ cd terraform-provider-lima
$ make build
$ make test
```

## Before opening a pull request

1. Run `make check` for formatting, vet, unit tests, lint, build and generated
   docs. Use a `golangci-lint` build compatible with the project's Go version.
   See the [CI version](.github/workflows/lint.yml).
2. For Lima changes, verify the commands with real `limactl`, update the
   [CLI contract](docs/development/lima-cli-contract.md) and any affected
   fixtures in `internal/testutil/fixtures/`, and run [acceptance tests](#acceptance-testing).
3. Update [documentation](#documentation) and the [changelog](CHANGELOG.md)
   for user-visible changes. Include migration steps for breaking changes.
4. Keep commits focused. Use Conventional Commit prefixes such as `fix:`,
   `feat:`, `docs:`, `test:`, `ci:` and `chore:`.

Run `make help` for all targets.

## Architecture

| Layer | Responsibility |
| --- | --- |
| `internal/provider` | Terraform schemas, plans, state and diagnostics |
| `internal/lima` services | Decide when to run commands based on observed state |
| `internal/lima.ExecClient` | Resolve the binary, build arguments and environment, execute, cancel, parse output and redact errors |

Keep command construction in the adapter and Terraform framework types out
of the services, except for logging. Pass arguments separately to
`exec.CommandContext` and prefer machine-readable output.

Use only the public `limactl` interface. Never edit files or delete directories
under `LIMA_HOME`, import Lima internals, invoke a shell or control QEMU,
Virtualization.framework or SSH directly.

### Adding an in-place update

Require a supported non-interactive CLI operation, safe stop and restart
handling, and a refresh that reflects the result. Test the real edit and
the state recorded when restart fails. Otherwise use `RequiresReplace`
and explain the reason in the resource docs.

## Tests

- Write a failing test before the fix. Prefer independent, table-driven tests.
  Run them in parallel when they don't mutate process state.
- Unit tests must work without VMs. `TestReal*` tests use `limactl` when
  installed and skip otherwise.
- Use [the provider harness](internal/provider/harness_test.go) for lifecycle
  methods. It sets up framework responses, including null initial state for
  create and update.
- [FakeLimactl](internal/testutil/fake_limactl.go) simulates execution while
  exercising real argument handling and parsing. Match observed behaviour
  when extending it. For example, a disk lock requires a running holder.
- Use `make test-race` to check concurrency and `make cover` for coverage.

## Acceptance testing

**These tests create real VMs and disks.** Both targets set `TF_ACC=1`.

```console
$ make testacc
$ make testacc-run RUN=TestAccInstanceBasic
```

The suite creates an isolated `LIMA_HOME` under `/tmp` and removes it on exit.
To choose a location, set `LIMA_PROVIDER_ACC_HOME` to a short, dedicated
test directory. The suite refuses the default `~/.lima`.

Use short, unique names and register cleanup even on failure. Use
`accVMType` and `accMountDir` for portable backend and path selection.

### Recovering from an interrupted run

An interrupted process can leave VMs running. **Check the target first.**
A sweep removes all instances and disks in the selected home, including
protected test instances. It removes instances first to release disk locks.

```console
$ make sweep SWEEP_HOME=/tmp/ltfacc12345  # use the path printed by the run
$ make sweep                              # LIMA_PROVIDER_ACC_HOME or /tmp/ltfci
$ make sweep-tmp                          # all /tmp/ltfacc* homes and /tmp/ltfci
```

The sweep refuses an empty path and the default Lima home. Review any
reported failures. `sweep-tmp` also removes the matching directories.

## Continuous integration

[Unit and race tests](.github/workflows/test.yml) run on Linux amd64,
Linux arm64 and macOS 15. [VM tests](.github/workflows/acceptance.yml)
run on Linux amd64 with QEMU and both CLIs. Linux arm64 emulation exceeded
Lima's boot timeout. Run the `vz` suite locally on macOS before releasing.

### CLI compatibility

CI validates [the compatibility fixture](test/compat/main.tf) with Terraform
1.0.0, 1.5.7 and latest, plus OpenTofu 1.6.0 and latest. It checks examples
with the latest CLIs because some use newer syntax, such as Terraform 1.2
preconditions.

`TestShippedHCLUsesOnlyRealAttributeNames` checks nested attribute names that
CLI validation can miss.

## Documentation

Edit [templates](templates/) for prose and `MarkdownDescription` in
[the schema](internal/provider/) for attribute references. Run `make docs`
and commit the generated Registry pages. `make docs-check` compares them
with a fresh build using the `tfplugindocs` version in `go.mod`.

Keep the README and resource update tables aligned with plan modifiers,
and timeout defaults aligned with `lima.DefaultTimeouts`. Edit the
[development guides](docs/development/) directly.

## Running your own build against a real configuration

### Development override

After `make build`, point `~/.terraformrc` or `~/.tofurc` at the **directory**
containing the binary.

```hcl
provider_installation {
  dev_overrides {
    "guidoiaquinti/lima" = "/absolute/path/to/terraform-provider-lima"
  }
  direct {}
}
```

Check for the override warning on `plan` and `apply`. You can skip `init`
for the overridden provider. If you need modules or other providers,
`init` can still download and lock a Registry release of Lima.

### Filesystem mirror

Use a mirror to exclude the Registry for this provider. Choose a stable
version that matches your test configuration.

```console
$ make build
$ V=0.1.0
$ DIR="$PWD/mirror/registry.terraform.io/guidoiaquinti/lima/$V/$(go env GOOS)_$(go env GOARCH)"
$ mkdir -p "$DIR"
$ cp terraform-provider-lima "$DIR/terraform-provider-lima_v$V"
```

```hcl
provider_installation {
  filesystem_mirror {
    path    = "/absolute/path/to/mirror"
    include = ["guidoiaquinti/lima"]
  }
  direct {
    exclude = ["guidoiaquinti/lima"]
  }
}
```

Use a disposable test directory. Rebuilding the same version changes its
checksum, so initialise a fresh test directory or regenerate the test lock
file. `make install` installs under `~/.terraform.d/plugins/` for user-wide use.

## Releasing

Follow the [release checklist](docs/development/releasing.md) for signing,
tagging, publishing the draft and checking Registry installation.

## Licence

Contributions use [Apache 2.0](LICENSE) without a separate CLA. Start new Go
files with this header and a blank line before the package comment.

```go
// Copyright 2026 Guido Iaquinti
// SPDX-License-Identifier: Apache-2.0

package lima
```

Avoid copyleft dependencies. GoReleaser generates `THIRD-PARTY-NOTICES.md`
from linked modules. Run `make notices` to inspect it locally.
