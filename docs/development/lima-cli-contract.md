# Lima CLI contract

These observations come from Lima 2.2.0 on macOS arm64 with Go 1.26.5.
Mutating tests used an isolated `LIMA_HOME` under `/tmp`. Update this
reference and [the fixtures](../../internal/testutil/fixtures/) together
when verified CLI behaviour changes.

See the [command summary](#14-summary-of-commands-the-provider-invokes)
for the provider's exact invocations.

## 1. Non-interactive operation

`--tty=false` disables prompts and the editor even when stdout is a terminal.
`-y` and `--yes` are aliases.

## 2. Version

```console
$ limactl --version
limactl version 2.2.0
```

Parse the semantic version core. Development builds may append metadata
such as `-12-gabcdef`.

## 3. Host information — `limactl info`

The command returns one JSON object. Filter template names beginning with
`_` to exclude internal fragments such as `_images/` and `_default/`.

| Key             | Example                                    | Used for                      |
| --------------- | ------------------------------------------ | ----------------------------- |
| `version`       | `"2.2.0"`                                  | `lima_host.lima_version`      |
| `limaHome`      | `"/Users/alice/.lima"`                     | `lima_host.lima_home`         |
| `vmTypes`       | `["qemu","vz","krunkit"]`                  | `lima_host.vm_types`          |
| `hostOS`        | `"darwin"`                                 | `lima_host.host_os`           |
| `hostArch`      | `"aarch64"`                                | `lima_host.host_arch`         |
| `templates`     | `[{"name":"docker","location":"..."}]`     | `lima_host.templates`         |
| `defaultTemplate` | full resolved LimaYAML document          | Omitted (large document)      |
| `identityFile`  | `"/Users/alice/.lima/_config/user"`        | Omitted (private key path)   |

## 4. Listing and inspecting — `limactl list`

### 4.1 NDJSON output

```console
$ limactl list --format json
{"name":"second","hostname":"lima-second","status":"Stopped",...}
{"name":"tfdisco","hostname":"lima-tfdisco","status":"Stopped",...}
```

Decode one object per line with a streaming decoder. An empty home produces
empty stdout and a warning on stderr.

### 4.2 `--all-fields` is required

| Availability | Keys |
| --- | --- |
| Default | `name`, `hostname`, `status`, `dir`, `vmType`, `arch`, `cpus`, `memory`, `disk`, `sshConfigFile`, `config` |
| While running | `hostAgentPID`, `driverPID` |
| When non-zero | `sshLocalPort` |
| Only with `--all-fields` | `sshAddress`, `protected`, `limaVersion`, `HostOS`, `HostArch`, `LimaHome`, `IdentityFile` |

Preserve the capitalised keys in JSON tags. Keep `IdentityFile` out of state.

### 4.3 Sizes

Compare top-level integer byte counts for drift. The resolved `config`
contains strings.

```json
{
  "memory": 1073741824,
  "disk": 8589934592,
  "config": { "memory": "1GiB", "disk": "8GiB" }
}
```

### 4.4 SSH user

`config.user.name` matched the generated `ssh.config` user (`alice`).

### 4.5 SSH after stop

`sshAddress` and `sshLocalPort` retained `127.0.0.1` and `61627` after stop.
Treat both as last known values.

### 4.6 Missing instances

`limactl list --format json --all-fields NAME` matches names exactly.

| Argument            | Exit | stdout            |
| ------------------- | ---- | ----------------- |
| an existing name    | 0    | one JSON object   |
| a missing name      | 1    | *nothing*         |
| existing + missing  | 1    | the existing one  |

Check cancellation first. For a single name, a failed command with empty
stdout indicates absence. Keep the stderr markers `unmatched instances`
and `No instance matching` as fallbacks. Disk lookups require a full list.

### 4.7 Status vocabulary

The test host reported `Running` and `Stopped`. The provider also maps
`Uninitialized` and `Installing` to `creating`, `Broken` to `broken`,
and empty or unrecognised values to `unknown`. Preserve the original in
`raw_status`.

## 5. Creating — `limactl create`

The command takes one source, either a file, URL, `template:NAME` or
`-` for stdin.

### 5.1 Composition with `base:`

The provider renders one temporary YAML file. Typed attributes override
the template or raw configuration, then `config_overrides` applies last.

```yaml
base:
  - template:alpine
cpus: 2
memory: 1GiB
disk: 8GiB
mounts:
  - location: /private/tmp/x
    writable: false
portForwards:
  - guestPort: 8080
    hostPort: 18080
    proto: tcp
provision:
  - mode: system
    script: |
      #!/bin/sh
      echo hello
```

```console
$ limactl validate t.yaml
level=info msg="`t.yaml`: OK"
$ limactl create --tty=false --name=tfdisco t.yaml
... level=info msg="Run `limactl start tfdisco` to start the instance."
```

The resulting instance had 2 CPUs, 1 GiB RAM and an 8 GiB disk.

### 5.2 Creation flags

Create uses the same document for hashing, validation and creation.
The provider reserves `--set` for edits (§12.7).

### 5.3 Duplicate name

```console
$ limactl create --tty=false --name=tfdisco t.yaml
level=fatal msg="instance `tfdisco` already exists"
```

Check for an existing instance under the instance lock first. As a fallback,
match the closing backtick before ` already exists` to distinguish a name
collision from the key generation failure below.

### 5.4 Concurrent first creates

Of four simultaneous creates in an empty home, one succeeded. The others
raced on Lima's shared keypair in `<LIMA_HOME>/_config/user`.

```text
level=fatal msg="failed to run [ssh-keygen -t ed25519 -q -N  -C lima -f <home>/_config/user]:
  \"<home>/_config/user already exists.\nOverwrite (y/n)? \": exit status 1"
```

`Service.awaitSharedSetup` serialises creates until the first registration
in the process. Subsequent creates can run concurrently.

### 5.5 Initial state

Creation leaves the instance `Stopped`. Starting it requires a separate call.

### 5.6 Name length

The SSH socket path `<LIMA_HOME>/<name>/ssh.sock.<16 digits>` must fit
`UNIX_PATH_MAX`. Check `len(LIMA_HOME) + len(name) + 27 < 104` with the
resolved home and prefixed name. Keep acceptance test homes short.

## 6. Validating — `limactl validate`

Validation checks syntax, types and semantic rules without starting a VM.
Strip YAML source excerpts from diagnostics.

```console
$ limactl validate t.yaml       # exit 0
level=info msg="`t.yaml`: OK"

$ limactl validate bad.yaml     # exit 1
level=fatal msg="failed to unmarshal YAML (bad.yaml): [1:7] cannot unmarshal
  string into Go struct field LimaYAML.CPUs of type int
>  1 | cpus: \"notanumber\"
             ^"
```

Lima rejects guest system mount points such as `/etc` and `/usr`.
On macOS, specify a guest `mount_point` when sharing `/tmp`.

## 7. Starting — `limactl start`

`limactl start --tty=false tfdisco` blocked for about 55 seconds on Alpine
and exited 0 at `READY`. Poll to confirm the final status.

### 7.1 Degraded starts

A guest agent failure on CI returned exit 1 with a running VM.

```text
error: [guest agent does not seem to be running; port forwards will not work]
warning: DEGRADED. The VM seems running, but file sharing and port forwarding
         may not work.
fatal: degraded, status={Running:true Degraded:true Exiting:false ...}
```

After a failed start, inspect the instance. Accept `Running` with a warning
about forwarding and file sharing. Propagate the error for other states.

### 7.2 Start timeout

Lima 2.2.0 retries host agent requirements 200 times at three-second
intervals (`pkg/hostagent/requirements.go`). The CLI's separate
`--timeout` also defaults to ten minutes. The provider leaves it unset.

## 8. Stopping — `limactl stop`

Graceful stop waits for shutdown. Inspect first and skip stopped VMs.

```console
$ limactl stop --tty=false tfdisco
level=fatal msg="expected status `Running`, got `Stopped` (maybe use `limactl stop -f`?)"
```

## 9. Deleting — `limactl delete`

`--force` stops a running VM and removes its directory. Deleting an absent
instance succeeds with a warning.

```console
$ limactl delete --tty=false second
level=warning msg="Ignoring non-existent instance `second`"
$ echo $?
0
```

## 10. Protection — `limactl protect` / `unprotect`

`limactl protect` sets `protected: true` in `list --all-fields`.
Deletion fails even with `--force`. Require explicit unprotection.

```console
$ limactl delete --tty=false second
level=fatal msg="failed to delete instance `second`: instance is protected to
  prohibit accidental removal (Hint: use `limactl unprotect`)"
```

## 11. SSH information

`limactl show-ssh` is deprecated and rejects `--format json`. Derive
`SSHInfo` from `limactl list --format json --all-fields`.

| SSH field   | Source                    |
| ----------- | ------------------------- |
| address     | `sshAddress`              |
| port        | `sshLocalPort`            |
| user        | `config.user.name`        |
| config file | `sshConfigFile`           |
| hostname    | `hostname`                |

## 12. Editing — `limactl edit`

### 12.1 Explicit flags need no editor

```console
$ limactl edit --tty=false --cpus 4 --memory 2 edt
level=info msg="Instance `edt` configuration edited"
$ echo $?
0
```

The VM changed from 2 to 4 CPUs and 1 to 2 GiB RAM. Unspecified fields
were preserved.

### 12.2 The instance must be stopped

```console
$ limactl edit --tty=false --cpus 3 edt     # while Running
level=fatal msg="cannot edit a running instance"
$ echo $?
1
```

The running VM remained unchanged. Stop before editing and restart only
when requested.

### 12.3 Disk growth

```console
$ limactl edit --tty=false --disk 12 edt    # from 8GiB
level=info msg="Instance `edt` configuration edited"        # exit 0

$ limactl edit --tty=false --disk 4 edt     # from 12GiB
level=fatal msg="the YAML is invalid, saved the buffer as `lima.REJECTED.yaml`:
  field `disk`: shrinking the disk (12GiB --> 4GiB) is not supported"
```

Reject shrinking during planning. Lima leaves the rejected YAML in the
instance directory for inspection.

### 12.4 Memory and disk units

`--memory` and `--disk` take GiB as `float32`. Whole MiB sizes below 16 TiB
are exactly representable. Reject conversions that change the byte count.

| Requested  | Flag value  | Bytes reported | Exact |
| ---------- | ----------- | -------------- | ----- |
| `8GiB`     | `8`         | 8589934592     | yes   |
| `1000MiB`  | `0.9765625` | 1048576000     | yes   |
| `7000MiB`  | `6.8359375` | 7340032000     | yes   |
| `512MiB`   | `0.5`       | 536870912      | yes   |
| `16GiB`    | `16`        | 17179869184    | yes   |

Lima may store `1000MiB` as `0.9765625GiB`. Compare bytes (§4.3).

### 12.5 Flag selection

Use typed flags for CPU, RAM and disk size. Use `--set` for mounts, port
forwards and disk attachments.

### 12.6 Restart after resizing

```console
$ limactl edit --tty=false --cpus 2 --memory 1 edt
$ limactl start --tty=false edt
level=info msg="READY. Run `limactl shell edt` to open the shell."      # exit 0
```

### 12.7 Mounts and port forwards

`--mount-only /private/tmp:w` discarded the inherited home mount and
changed the guest mount point from `/workspace` to `/private/tmp`.
The flag accepts only `location[:w]`. Use JSON lists in yq expressions
to preserve guest paths and forward settings.

```console
$ limactl edit --tty=false \
    --set '.mounts = [{"location":"/private/tmp","mountPoint":"/workspace","writable":true}]' mnt
$ limactl edit --tty=false \
    --set '.portForwards = [{"guestPort":9090,"hostPort":19090,"proto":"tcp"}]' mnt
```

Encode values with `json.Marshal`. A path containing spaces and a double
quote round-tripped exactly. See `limactl help yq-restrictions` for disabled
operators, including `env`, `load`, `load_str` and `system`.

Lima defaults omitted host and guest addresses to `127.0.0.1`. Verify
edited forwards against `config.portForwards` before restarting. The
stopped-instance test also confirmed a host-only change from `0.0.0.0`
to `127.0.0.1` with Lima 2.3.2.

### 12.8 Editing merged lists

On creation, Lima puts declared mounts before template entries.

```text
[0] /private/tmp     -> /workspace          (declared)
[1] /private/var/tmp -> /scratch            (declared)
[2] /Users/alice     -> /Users/alice        (from template:_default/mounts)
```

On edit, `--set` replaces the resolved list without reapplying the base.
Subtract previously managed entries, then append remaining inherited
entries to the new declarations. Match mounts by location and forwards
by guest port and protocol. Refresh exposes missing or changed entries
for in-place repair. Compare the result against a fresh creation in
acceptance tests.

### 12.9 Resolving templates

`limactl template copy --fill -- <ref> -` prints resolved YAML without
creating a VM. The `--` keeps a leading dash in the reference from turning
it into an option. Verified with Lima 2.3.2.

| Template          | Resolved image                                     |
| ----------------- | -------------------------------------------------- |
| `template:alpine` | `dl-cdn.alpinelinux.org/.../nocloud_alpine-…qcow2`  |
| `template:ubuntu` | `cloud-images.ubuntu.com/.../ubuntu-26.04-…img`     |
| `template:docker` | `cloud-images.ubuntu.com/.../ubuntu-26.04-…img`     |

Warn when the image lists have no overlap. Ubuntu and Docker share an
image, so a match cannot establish the exact template.

### 12.10 Replacement

The provider replaces VMs for architecture changes, backend switches and
provisioning changes. It avoids switching a live installation to a different
backend via `--vm-type`. See the [update table](../resources/instance.md#update-versus-replacement).

### 12.11 Clearing inherited keys

With `rocky-9.yaml` as the base, `limactl template copy --fill` resolved
these child documents as follows.

| Child document  | Resolved mounts       |
| --------------- | --------------------- |
| (key absent)    | `/Users/alice`        |
| `mounts: []`    | `/Users/alice`        |
| `mounts: null`  | (none)                |
| `mounts: [X]`   | `X`, `/Users/alice`   |

Preserve explicit `null` in generated YAML. The provider also rewrites
empty sequences in `config_overrides` to `null`. After the base merge,
`--set '.mounts=[]'` clears the resolved list directly (§12.8).

Real Alpine instances confirmed the effect of `mounts: null`.

```console
$ limactl list --format json --all-fields | jq -c '{name, mounts: [.config.mounts[]?.location]}'
{"name":"fixed","mounts":[]}
{"name":"plain","mounts":["/Users/alice"]}
```

Lima accepted `null` for `cpus`, `memory`, `disk`, `vmType`, `arch`,
`containerd`, `provision`, `portForwards`, `additionalDisks`, `networks`,
`env` and `ssh`. It rejected `images: null` because images are required.

## 13. Disks — `limactl disk`

### 13.1 Disk list output

`limactl disk list --json` returns NDJSON. An empty home yields empty
stdout and exit 0. Filter by name in the provider.

```console
$ limactl disk list --json
{"name":"data","size":1073741824,"format":"raw","dir":"/private/tmp/ltfdisk/_disks/data","instance":"","instanceDir":"","mountPoint":"/mnt/lima-data"}
```

| Field         | Meaning                                                     |
| ------------- | ----------------------------------------------------------- |
| `name`        | disk name                                                     |
| `size`        | **bytes as integer**                                          |
| `format`      | the format Lima detects on disk, see §13.3                    |
| `dir`         | `<LIMA_HOME>/_disks/<name>`                                   |
| `instance`    | instance currently holding the disk, `""` when free           |
| `instanceDir` | that instance's directory, `""` when free                     |
| `mountPoint`  | guest path, defaulting to `/mnt/lima-<name>`                  |

### 13.2 Exit codes

| Operation                  | Exit | Message                                                     |
| -------------------------- | :--: | ----------------------------------------------------------- |
| create a duplicate         |  1   | ``disk `data` already exists (`…/_disks/data`)``              |
| delete a non-existent disk |  0   | ``Ignoring non-existent disk `nosuch` ``          |
| resize smaller             |  1   | ``specified size `512MiB` is less than the current disk size `2GiB`. Disk shrinking is currently unavailable`` |
| resize to the same size    |  0   | idempotent                                                    |
| resize larger              |  0   | ``Resized disk `data` ``                                       |

### 13.3 Requested and stored formats

```console
$ limactl disk create q2 --size 1GiB --format qcow2
level=info msg="Creating qcow2 disk `q2` with size 1GiB"

$ limactl disk list --json | grep q2
{"name":"q2", … "format":"raw", …}
```

On `vz`, Lima converted the requested qcow2 disk to a sparse raw file.
Keep the request in `format` and expose the stored format as `actual_format`.

### 13.4 Disk locks

`additionalDisks: [{name: data}]` on a stopped VM left `instance` empty.
Starting it set `instance` and `instanceDir`. The fields identify the
current lock holder.

### 13.5 Deleting or resizing a locked disk

```console
$ limactl disk delete data
level=fatal msg="cannot delete disk `data` in use by instance `wd`"          # exit 1

$ limactl disk resize data --size 4GiB
level=fatal msg="cannot resize disk `data` used by running instance `wd`.
  Please stop the VM instance"                                                # exit 1
```

Ask the user to stop the holder. Never force `disk unlock` because unlocking
a disk while the VM is writing risks corruption.

### 13.6 Changing attachments

```console
$ limactl edit --tty=false --set '.additionalDisks = [{"name":"q2"},{"name":"rawd"}]' wd
# resolved: [{"name": "q2"}, {"name": "rawd"}]

$ limactl edit --tty=false --set '.additionalDisks = []' wd
# resolved: null
```

Treat `null` and `[]` as equivalent when reading an empty list.

## 14. Summary of commands the provider invokes

| Purpose        | Command                                                     |
| -------------- | ----------------------------------------------------------- |
| version        | `limactl --version`                                           |
| host info      | `limactl info`                                                |
| inspect / list | `limactl list --format json --all-fields [NAME]`              |
| validate       | `limactl validate <tmpfile>`                                  |
| create         | `limactl create --tty=false --name=<name> <tmpfile>`          |
| resize         | `limactl edit --tty=false [--cpus N] [--memory G] [--disk G] <name>` |
| remount        | `limactl edit --tty=false --set '.mounts = [...]' <name>`     |
| re-forward     | `limactl edit --tty=false --set '.portForwards = [...]' <name>` |
| attach disks | `limactl edit --tty=false --set '.additionalDisks = [...]' <name>` |
| start          | `limactl start --tty=false <name>`                            |
| stop           | `limactl stop --tty=false <name>`                             |
| delete         | `limactl delete --tty=false --force <name>`                   |
| resolve template | `limactl template copy --fill -- <ref> -`                   |
| disk list      | `limactl disk list --json`                                    |
| disk create    | `limactl disk create <name> --size <s> [--format <f>]`        |
| disk resize    | `limactl disk resize <name> --size <s>`                       |
| disk delete    | `limactl disk delete <name>`                                  |
| protect        | `limactl protect <name>`                                      |
| unprotect      | `limactl unprotect <name>`                                    |

The provider never writes, moves or deletes files under `LIMA_HOME` directly.
