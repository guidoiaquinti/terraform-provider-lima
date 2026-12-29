# Releasing

Pushing a `v*` tag starts the [release workflow](../../.github/workflows/release.yml).
[GoReleaser](../../.goreleaser.yml) builds, signs and uploads a **draft**.
Publish it manually after reviewing the assets.

## One-time setup

Use a public repository and a GPG signing key. Generate a key if needed,
record its fingerprint and check the expiry date.

```console
$ gpg --full-generate-key
$ gpg --list-secret-keys --keyid-format=long
```

Set `FINGERPRINT` to the signing key fingerprint. From the repository,
store the private key and its passphrase in GitHub Actions secrets.

```console
$ gpg --armor --export-secret-keys "${FINGERPRINT:?Set the signing key fingerprint}" | gh secret set GPG_PRIVATE_KEY
$ gh secret set PASSPHRASE
$ gh secret list
```

In the [Terraform Registry](https://registry.terraform.io), sign in with
GitHub, choose **Publish → Provider**, select this repository and paste
only the **public** key.

```console
$ gpg --armor --export "$FINGERPRINT"
```

## Per-release checklist

### 1. Choose a version

Before 1.0, use a minor bump for breaking changes to configuration, state,
replacement rules or import IDs. Reserve patches for fixes. When in doubt,
choose a minor bump. See [versioning](../../README.md#versioning-and-stability).

### 2. Prepare the release commit

- In [the changelog](../../CHANGELOG.md), move Unreleased entries to
  `## [X.Y.Z] - YYYY-MM-DD`. Add a fresh Unreleased section and update
  both comparison links. Include migration steps for breaking changes.
- Set `main.go` and `Makefile` defaults to `X.Y.Z-dev`.
- On a minor bump, update the README and provider example pins and the
  compatibility table in `templates/index.md.tmpl`. Run `make docs`.
- Run `make check` and `make testacc`, including local macOS `vz` coverage.
  Commit the verified changes before tagging.

### 3. Tag and push

Replace `X.Y.Z` with the release version. GoReleaser strips the leading
`v` for the binary version and marks tags such as `v0.2.0-rc1` as prereleases.

```console
$ VERSION=X.Y.Z
$ git tag "v$VERSION"
$ git push origin "v$VERSION"
```

### 4. Review and publish the draft

After the workflow succeeds, check the release notes and assets.

```console
$ gh release view "v$VERSION" --json assets -q '.assets[].name'
```

Expect platform ZIPs for macOS, Linux and Windows on amd64 and arm64,
plus these files with the prefix `terraform-provider-lima_X.Y.Z_`.

| Suffix | Check |
| --- | --- |
| `SHA256SUMS` | Includes every ZIP and the manifest |
| `SHA256SUMS.sig` | Signature from the registered key |
| `manifest.json` | Declares protocol 6 |

The Registry cannot ingest a draft. Publish after all checks pass.

```console
$ gh release edit "v$VERSION" --draft=false
```

### 5. Confirm installation

Allow time for Registry ingestion. In a clean directory without development
overrides or mirrors, save this as `main.tf`. Replace `0.1.2` with the exact
release version.

```hcl
terraform {
  required_providers {
    lima = {
      source  = "guidoiaquinti/lima"
      version = "0.1.2"
    }
  }
}
```

Run `terraform init` and confirm it installs the signed release.

### 6. Open the next version

Update `main.go` and `VERSION` in the Makefile to the next expected version
with a `-dev` suffix, normally the next patch.

## Provider address

Keep `registry.terraform.io/guidoiaquinti/lima` in `main.go` aligned with
`HOSTNAME`, `NAMESPACE` and `NAME` in the Makefile. Examples use the
short form `guidoiaquinti/lima`.
