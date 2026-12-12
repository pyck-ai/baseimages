# Nginx Image

A hardened, unprivileged nginx image pre-configured for serving Single Page Applications (SPAs) with OpenTelemetry tracing support.

## Based on

[`nginxinc/nginx-unprivileged`](https://github.com/nginxinc/docker-nginx-unprivileged) — the official unprivileged nginx image, `-otel` variant (includes the OpenTelemetry module).

Current versions are defined in [`buildargs.conf`](../../buildargs.conf).

## Tags

| Tag | Description |
|-----|-------------|
| `nginx:latest` | Most recent build |
| `nginx:<major>.<minor>` | Minor-version alias |
| `nginx:<major>` | Major-version alias |

`NGINX_VERSION` tracks the upstream `nginxinc/nginx-unprivileged` image at `<major>.<minor>` granularity, so there is no three-part `nginx:<major>.<minor>.<patch>` tag.

## What is included

### Configuration

| File | Destination | Purpose |
|------|-------------|---------|
| `nginx.conf` | `/etc/nginx/nginx.conf` | Main nginx config — temp paths in `/tmp`, JSON + plain access logs, OTel module loaded, gzip enabled |
| `conf.d/default.conf` | `/etc/nginx/conf.d/default.conf` | SPA server block — listens on 8080, static asset caching, SPA fallback routing |
| `conf.d/00-security-headers.conf` | `/etc/nginx/conf.d/00-security-headers.conf` | Default security headers (`X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`), all with `always` (see "Security headers") |
| `conf.d/otel.conf` | `/etc/nginx/conf.d/otel.conf` | OpenTelemetry config — exporter endpoint, trace sampling |
| `index.html` | `/app/index.html` | Placeholder page shown when no SPA is mounted |

### Ports

| Port | Protocol | Description |
|------|----------|-------------|
| 8080 | TCP | HTTP |

### OpenTelemetry

The OTel module (`ngx_otel_module.so`) is loaded but tracing is off by default (`otel_trace off`). To enable, configure an OTel Collector endpoint in `conf.d/otel.conf` or provide your own override and set `otel_trace on`.

### Security headers

Every response, including `/health`, `/static/` and the SPA fallback, carries:

| Header | Value |
|--------|-------|
| `X-Frame-Options` | `SAMEORIGIN` |
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |

The defaults are in `conf.d/00-security-headers.conf`, at `http` level. nginx does not inherit `add_header` into a location that sets its own (such as the `Cache-Control` locations), so `nginx.conf` sets `add_header_inherit merge;` in the `http` block before it includes `conf.d/` (nginx 1.29.3 or later). No `Content-Security-Policy` is set; that is the app's decision.

To add headers, put a file named `conf.d/<NN>-<name>.conf` in `/etc/nginx/conf.d/`, for example `50-csp.conf`. `add_header_inherit merge` makes its headers reach every location. Files load in alphabetical order.

```dockerfile
FROM ghcr.io/pyck-ai/baseimages/nginx:latest
COPY csp.conf /etc/nginx/conf.d/50-csp.conf   # add_header Content-Security-Policy "frame-ancestors 'self'" always;
```

To change or switch off the defaults, replace `00-security-headers.conf`: mount or `COPY` a file of the same name, or an empty one.

### Default user

Runs as `nonroot` (uid/gid 1001, the org standard) by default; `USER` is the numeric `1001:1001` so kubelet `runAsNonRoot: true` can verify it. `nginx` is now another name for uid/gid 1001 (listed after `nonroot`, so `id` prints `nonroot`), so `USER nginx`, `chown nginx:nginx` and `--user nginx` keep working. Uid/gid 101 is no longer used and has no passwd entry; pods with `runAsUser: 101` still start, running with group 0. `/var/cache/nginx`, `/etc/nginx` and `/app` are owned by `1001:0` with group write kept, so arbitrary-uid platforms (group 0) still work. Pods that pin `runAsUser`/`fsGroup` 101 should move to 1001 to match. `WORKDIR` is `/app`. Run with `--user 0` for a root shell to install packages or use the image as a build environment (see the "Override the nginx config" example below, which does this via `USER root`/`USER 1001:1001` in a derived Dockerfile).

## Usage

### Serve a SPA build

Mount your build output to `/app`:

```dockerfile
FROM ghcr.io/pyck-ai/baseimages/nginx:latest
COPY --from=build /dist /app
```

Or at runtime:

```sh
docker run -p 8080:8080 -v ./dist:/app ghcr.io/pyck-ai/baseimages/nginx:latest
```

### Override the nginx config

```dockerfile
FROM ghcr.io/pyck-ai/baseimages/nginx:latest
USER root
COPY my-site.conf /etc/nginx/conf.d/default.conf
USER 1001:1001
```

Replace only `default.conf` — avoid replacing `nginx.conf` unless absolutely necessary, as it carries the temp-path and OTel setup.

## Build

```sh
task build -- nginx
```
