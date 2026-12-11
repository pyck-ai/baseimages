# Base Images

Two hardened base images providing a consistent foundation for all other images in this repo.

## Variants

| Variant | Tag | Based on |
|---------|-----|----------|
| Alpine | `base:alpine` | `alpine:<alpine_version>` |
| Debian | `base:debian` | `debian:<debian_release>` |

Current versions are pinned in [`buildargs.conf`](../../buildargs.conf) (`ALPINE_VERSION`, `DEBIAN_RELEASE`).

## Tags

### Alpine tags

| Tag | Description |
|-----|-------------|
| `base:latest` | Most recent Alpine build |
| `base:alpine` | Most recent Alpine build |
| `base:alpine-<alpine_version>` | Exact Alpine version this build was made from |
| `base:alpine-<major>` | Latest build on that Alpine major |

### Debian tags

| Tag | Description |
|-----|-------------|
| `base:debian` | Most recent Debian build |
| `base:debian-<release>` | Debian release name this build was made from |

### Nonroot tags

The same images with `USER 1001` as the default user, for GitHub Actions `container:` jobs and other places that must not run as root. They add nothing else (built from `Dockerfile.nonroot` on top of the root image). Same package, so public like the rest.

| Tag | Description |
|-----|-------------|
| `base:alpine-nonroot` | `base:alpine` with `USER 1001` |
| `base:debian-nonroot` | `base:debian` with `USER 1001` |

## What is included

Both variants provide the same set of tools and conventions so downstream images can be written identically regardless of which distro they target. CA certificates are refreshed via `update-ca-certificates`, the timezone is set to UTC, `download.sh` is installed at `/usr/local/sbin/download.sh` (a checksum-verified binary download helper used by all downstream images to install third-party tools), and `git config --system --add safe.directory "*"` is set so git works inside any bind-mounted repository regardless of file ownership.

### Packages

| Package | Alpine | Debian | Purpose |
|---------|--------|--------|---------|
| age | `age` | `age` | File encryption tool |
| Bash | `bash` | `bash` | POSIX-plus shell |
| Build toolchain | `build-base`, `gcc`, `musl-dev`, `musl` | `build-essential`, `gcc` | C compiler and toolchain |
| CA certificates | `ca-certificates` | `ca-certificates` | TLS trust store |
| Core utils | `coreutils` | `coreutils` | GNU core utilities |
| curl | `curl` | `curl` | HTTP client |
| DNS lookup | `bind-tools` | `dnsutils` | dig/nslookup — Alpine ships `bind-tools`, Debian ships `dnsutils`; both provide the `dig` command |
| fd | `fd` | `fd-find` | Fast file finder — Debian ships the binary as `fdfind`; the Dockerfile symlinks it to `fd`, so the command is `fd` on both variants |
| file | `file` | `file` | File type detection |
| gawk | `gawk` | `gawk` | AWK implementation |
| gcompat (glibc shim) | `gcompat`, `libgcc`, `libstdc++` | _(built in)_ | glibc compatibility for prebuilt binaries |
| gettext / envsubst | `gettext-envsubst` | `gettext` | `envsubst` template substitution |
| git | `git` | `git` | Version control |
| GnuPG | `gnupg` | `gnupg` | GPG signing/verification |
| iputils (ping) | `iputils` | `iputils-ping` | ICMP ping |
| jq | `jq` | `jq` | JSON processor |
| Linux headers | `linux-headers` | `linux-headers-<arch>` | Kernel headers for native builds |
| make | `make` | `make` | Build automation |
| netcat | `netcat-openbsd` | `netcat-openbsd` | Port/health checks in CI scripts (`nc`) |
| OpenSSH client | `openssh-client` | `openssh-client` | SSH client |
| OpenSSL | `openssl` | `openssl` | TLS/cert CLI tooling |
| patch | `patch` | `patch` | Apply diffs |
| PostgreSQL client | `postgresql-client` | `postgresql-client` | psql/pg_dump/pg_isready for DB access in CI |
| rclone | `rclone` | `rclone` | Cloud storage sync |
| ripgrep | `ripgrep` | `ripgrep` | Fast recursive search |
| rsync | `rsync` | `rsync` | File sync |
| SQLite | `sqlite` | `sqlite3` | Local DB inspection — Alpine's package is named `sqlite` but Debian's is `sqlite3`; both provide the `sqlite3` command |
| tar | `tar` | `tar` | Archive tool |
| tzdata | `tzdata` | `tzdata` | Timezone database |
| unzip | `unzip` | `unzip` | Zip extraction |
| wget | `wget` | `wget` | HTTP downloader |
| xz | `xz` | `xz-utils` | LZMA compression |
| zip | `zip` | `zip` | Zip archiving |
| zstd | `zstd` | `zstd` | Zstandard compression |

### Tools

| Tool | Binary | Alpine | Debian | Source |
|------|--------|--------|--------|--------|
| [Task](https://taskfile.dev) | `task` | ✅ | ✅ | GitHub release, `TASKFILE_VERSION` |
| [flyctl](https://fly.io/docs/flyctl/) | `flyctl` | ✅ | ✅ | GitHub release, `FLYCTL_VERSION` |
| [GitHub CLI](https://cli.github.com) | `gh` | ✅ | ✅ | GitHub release, `GHCLI_VERSION` |
| [Helm](https://helm.sh) | `helm` | ✅ | ✅ | upstream release, `HELM_VERSION` |
| [kubectl](https://kubernetes.io/docs/reference/kubectl/) | `kubectl` | ✅ | ✅ | dl.k8s.io release, `KUBECTL_VERSION` |
| [kustomize](https://kustomize.io) | `kustomize` | ✅ | ✅ | GitHub release, `KUSTOMIZE_VERSION` |
| [shellcheck](https://github.com/koalaman/shellcheck) | `shellcheck` | ✅ | ✅ | GitHub release (static binary, checksum from the release API), `SHELLCHECK_VERSION`; not the distro package, so both variants and every image built on them carry one version |
| [SOPS](https://github.com/getsops/sops) | `sops` | ✅ | ✅ | GitHub release, `SOPS_VERSION` |
| [watchexec](https://github.com/watchexec/watchexec) | `watchexec` | ✅ | ✅ | GitHub release, `WATCHEXEC_VERSION` |

### Environment

| Variable | Value | Description |
|----------|-------|--------------|
| `DEBIAN_FRONTEND` | `noninteractive` | Debian only — suppresses interactive `apt-get`/`dpkg-reconfigure` prompts. Not set on Alpine. |

### Default user

**Build image, not a hardened runtime base** — if you `FROM` this for a deployment image, set `USER` in your final stage (same as the official `golang`/`python` images).

Runs as **root (uid 0) by default**. A `nonroot` account (uid/gid 1001, matching the uid our GitHub Actions runners execute as, so bind-mounted workspaces stay writable) still exists, and `/app` is nonroot-owned, so `--user 1001` drops privileges cleanly. `WORKDIR` is `/app`. The `-nonroot` tags (see "Nonroot tags") default to that account: user `nonroot`, uid/gid 1001, home `/home/nonroot`, declared as `USER 1001`.

## Usage

These images are not meant to be used directly in production. They serve as the base for downstream images in this repo (`static`, `golang`, etc.) and can be used as build stages in application Dockerfiles:

```dockerfile
FROM ghcr.io/pyck-ai/baseimages/base:alpine AS build
RUN ...

FROM ghcr.io/pyck-ai/baseimages/base:debian AS build
RUN ...
```

Run unprivileged instead of the root default:

```sh
docker run --rm --user 1001 ghcr.io/pyck-ai/baseimages/base:alpine id
```

Or use a `-nonroot` tag, which sets the user in the image itself:

```sh
docker run --rm ghcr.io/pyck-ai/baseimages/base:debian-nonroot id
```

## Build

```sh
task build -- base          # build both alpine and debian
task build -- base-alpine   # alpine only
task build -- base-debian   # debian only
task build -- base-alpine-nonroot base-debian-nonroot   # the -nonroot tags (build their root bases too)
```
