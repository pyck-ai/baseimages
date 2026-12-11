# Playwright Image

The [typescript](../typescript/README.md) Debian image plus Chromium's system libraries and the [Playwright](https://playwright.dev) Chromium browser, for CI jobs that run `container:` with this image and download nothing at run time. There is no Node.js in it: [Bun](https://bun.sh) runs the Playwright CLI and the consumers' scripts.

Why a separate image: `playwright install --with-deps` runs `apt-get` as root, and the hardened CI runner has no root in a job and no `sudo`, so the system libraries cannot be installed there. They are baked in here instead, and the runner image stays free of Playwright.

## Based on

Our [typescript](../typescript/README.md) Debian image (`typescript:debian`), itself built on [base](../base/README.md) (Debian). Playwright does not support Alpine (musl), so there is no Alpine variant.

The Playwright version is pinned in [`buildargs.conf`](../../buildargs.conf) (`PLAYWRIGHT_VERSION`) and bumped by Renovate.

## Tags

The image is published as tags of the existing, public `typescript` package, so no new GHCR package has to be made public by hand (as with the `base` `-nonroot` tags).

| Tag | Description |
|-----|-------------|
| `typescript:debian-playwright` | Most recent Playwright version |
| `typescript:debian-playwright-<version>` | Exact pinned Playwright version |

## What is included

### Packages

Everything `playwright install-deps chromium` installs for the pinned version on Debian: Chromium's shared libraries (NSS, ALSA, GBM, Pango, Cairo, the X11 libraries and others), `xvfb` and a set of fonts. The list is Playwright's own, not kept here, so it follows the Debian release and the Playwright version.

### Tools

| Tool | Binary | Source |
|------|--------|--------|
| [Playwright](https://playwright.dev) Chromium and Chromium headless shell | in `/ms-playwright` | `bunx playwright@<PLAYWRIGHT_VERSION> install chromium`, `PLAYWRIGHT_VERSION` in `buildargs.conf` |
| Node compatibility | `node` → `bun` | Symlink, as in [all-in-one](../all-in-one/README.md), so a script or a `package.json` command that calls `node` runs under Bun. This is not Node.js |

Everything else (`bun`, `bunx`) comes from the [typescript](../typescript/README.md) image. The image is not part of `all-in-one`: it is a CI job image and large, and Playwright supports Debian only.

### Environment

| Variable | Value | Description |
|----------|-------|--------------|
| `PLAYWRIGHT_BROWSERS_PATH` | `/ms-playwright` | Where Playwright looks for its browsers; owned by uid 1001 and writable. `/ms-playwright/.playwright-version` records the version that installed them |

Inherits `BUN_INSTALL` and `PATH` from [typescript](../typescript/README.md).

### Default user

**Build image, not a hardened runtime base**, like the other developer-tooling images.

Runs as **root (uid 0) by default**. The `nonroot` account (uid/gid 1001) exists, reachable via `--user 1001`, and owns `/ms-playwright` and `/bun`. `WORKDIR` is `/app`. The image adds no setuid or setgid file.

## Consumers

- **Lock exactly the same Playwright version** as `PLAYWRIGHT_VERSION` in [`buildargs.conf`](../../buildargs.conf) (`playwright` or `@playwright/test` pinned without `^`, and in the lock file). Browsers are keyed by revision, and a Playwright version wants exactly one.
- **Never pass `--with-deps`.** The libraries are in the image, and `apt-get` cannot run in a job.
- **On a version match**, `playwright install chromium` finds the revision and downloads nothing; a test needs no install step at all.
- **On a mismatch**, a job without an install step fails with `Executable doesn't exist at /ms-playwright/...`. A job with `playwright install chromium` downloads the other revision into `/ms-playwright` (writable, so no `EACCES` on `__dirlock`), which works but breaks the no-download rule for that job. Bump the consumer's lock and `PLAYWRIGHT_VERSION` together.
- Playwright starts Chromium with `--no-sandbox` unless a test sets `chromiumSandbox: true`; the image has no setuid sandbox helper.

## Usage

```yaml
jobs:
  e2e:
    runs-on: <your runner pool>
    container: ghcr.io/pyck-ai/baseimages/typescript:debian-playwright
    steps:
      - uses: actions/checkout@v4
      - run: bun install --frozen-lockfile
      - run: bunx playwright test
```

Run unprivileged instead of the root default:

```sh
docker run --rm --user 1001 ghcr.io/pyck-ai/baseimages/typescript:debian-playwright \
  bunx playwright --version
```

## Build

```sh
task build -- playwright          # or playwright-debian
```
