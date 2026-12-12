# syntax=docker/dockerfile:1

ARG NGINX_VERSION=1
ARG ALPINE_VERSION=3

FROM nginxinc/nginx-unprivileged:${NGINX_VERSION}-alpine${ALPINE_VERSION}-otel

EXPOSE 8080

USER root
# Org-standard nonroot account (uid/gid 1001), same as docker/base/Dockerfile.alpine.
# The upstream nginx user (101) is re-added as a second name for 1001, so `USER nginx`, `chown nginx:nginx` and
# `--user nginx` in integrations keep working. It is appended after nonroot so that uid/gid 1001 resolve to
# nonroot, as in the other images (adduser refuses a duplicate uid, hence the direct file appends). Home and
# shell are upstream's. Nothing refers to 101 any more.
RUN deluser nginx \
    && addgroup -g 1001 nonroot && adduser -D -u 1001 -G nonroot -s /bin/sh nonroot \
    && echo 'nginx:x:1001:' >> /etc/group \
    && echo 'nginx:x:1001:1001:nginx:/var/cache/nginx:/sbin/nologin' >> /etc/passwd \
    && echo 'nginx:!:20745:0:99999:7:::' >> /etc/shadow
COPY nginx.conf /etc/nginx/nginx.conf
COPY conf.d/ /etc/nginx/conf.d/
# Hand every path nginx writes to uid 1001, keeping group 0 (g+w upstream) for arbitrary-uid platforms.
RUN mkdir -p /app && chown -R 1001:0 /var/cache/nginx /etc/nginx /app

# Numeric on purpose: kubelet runAsNonRoot cannot verify a named user when the pod sets no runAsUser.
USER 1001:1001
WORKDIR /app
COPY --chown=1001:0 index.html /app/
