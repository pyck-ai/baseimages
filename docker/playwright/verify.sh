#!/bin/sh
# Verifies the assembled playwright image, run INSIDE the image as its default
# user (root). Invoked as:
#   docker run --rm --env-file buildargs.conf -e TARGET=playwright-debian \
#     -v $PWD/docker/playwright/verify.sh:/verify.sh:ro --entrypoint /bin/sh <ref> /verify.sh

fails=0
ok()  { echo "ok   $*"; }
bad() { echo "FAIL $*"; fails=$((fails + 1)); }

check_user() {
    if [ "$(id -u)" = "$1" ]; then ok "runs as uid $1"; else bad "runs as uid $(id -u), want $1"; fi
}

check_workdir() {
    if [ "$(pwd)" = "$1" ]; then ok "workdir is $1"; else bad "workdir is $(pwd), want $1"; fi
}

check_env() {
    if [ "$(printenv "$1")" = "$2" ]; then ok "$1=$2"; else bad "$1=$(printenv "$1"), want $2"; fi
}

check_cmd() {
    missing=
    for c in "$@"; do
        command -v "$c" >/dev/null 2>&1 || missing="$missing $c"
    done
    if [ -z "$missing" ]; then ok "on PATH: $*"; else bad "not on PATH:$missing"; fi
}

check_file() {
    missing=
    for f in "$@"; do
        [ -f "$f" ] || missing="$missing $f"
    done
    if [ -z "$missing" ]; then ok "file exists: $*"; else bad "missing file:$missing"; fi
}

# Runs a command and looks for a substring, so a version bump in buildargs.conf
# fails the check instead of silently passing.
check_version() {
    out=$(sh -c "$1" 2>&1)
    case "$out" in
        *"$2"*) ok "$1 reports $2" ;;
        *)      bad "$1 does not report $2: $out" ;;
    esac
}

check_writable_as() {
    u=$1
    shift
    missing=
    for d in "$@"; do
        su "$u" -s /bin/sh -c "mkdir -p '$d/.verify' && rmdir '$d/.verify'" 2>/dev/null || missing="$missing $d"
    done
    if [ -z "$missing" ]; then ok "writable by $u: $*"; else bad "not writable by $u:$missing"; fi
}

# Starts the headless shell and expects the page title in the DOM dump. A
# missing library fails here (the class of bug a build cannot see) and
# --dump-dom exercises the renderer. The data: URL needs no network, so the
# launch fetches nothing.
check_launch_as() {
    u=$1
    out=$(su "$u" -s /bin/sh -c "'$shell' --no-sandbox --dump-dom 'data:text/html,<title>pw-ok-$u</title>'" 2>&1)
    case "$out" in
        *"<title>pw-ok-$u</title>"*) ok "chrome-headless-shell renders a page as $u" ;;
        *)                          bad "chrome-headless-shell renders a page as $u: $out" ;;
    esac
}

check_user 0
check_workdir /app
check_env BUN_INSTALL /bun
check_env PLAYWRIGHT_BROWSERS_PATH /ms-playwright

if case "$PATH" in *"/bun/bin"*) true ;; *) false ;; esac; then
    ok "PATH contains /bun/bin"
else
    bad "PATH contains /bun/bin"
fi

check_cmd bun bunx node
check_version "bun --version" "$BUN_VERSION"

# `node` is a link to bun (as in all-in-one), not a Node.js install: the image
# promises that scripts calling `node` run, nothing about the Node API.
if [ "$(readlink /usr/local/bin/node)" = /usr/local/bin/bun ]; then
    ok "node is a link to bun"
else
    bad "node is $(readlink -f /usr/local/bin/node), want a link to /usr/local/bin/bun"
fi
if ! command -v npm >/dev/null 2>&1 && ! command -v npx >/dev/null 2>&1; then
    ok "npm and npx are absent"
else
    bad "npm or npx is present, this image has no Node.js"
fi

# The browsers belong to uid 1001 and are writable, so a consumer on another
# version downloads its revision instead of failing with EACCES on
# /ms-playwright/__dirlock.
check_writable_as nonroot /ms-playwright
if [ "$(stat -c %u:%g /ms-playwright)" = 1001:1001 ]; then
    ok "/ms-playwright is owned by 1001:1001"
else
    bad "/ms-playwright is owned by $(stat -c %u:%g /ms-playwright), want 1001:1001"
fi

# The Dockerfile records the version it installed the browsers with; a bump in
# buildargs.conf that did not rebuild them fails here.
if [ "$(cat /ms-playwright/.playwright-version 2>/dev/null)" = "$PLAYWRIGHT_VERSION" ]; then
    ok "browsers were installed by playwright $PLAYWRIGHT_VERSION"
else
    bad "browsers were installed by playwright $(cat /ms-playwright/.playwright-version 2>&1), want $PLAYWRIGHT_VERSION"
fi

check_file /ms-playwright/chromium-*/INSTALLATION_COMPLETE \
    /ms-playwright/chromium_headless_shell-*/INSTALLATION_COMPLETE

shell=
for f in /ms-playwright/chromium_headless_shell-*/chrome-headless-shell-linux*/chrome-headless-shell; do
    shell=$f
done
check_file "$shell"
check_launch_as root
check_launch_as nonroot

# No setuid or setgid file may come in with Chromium's libraries: these are
# the ones the Debian base (shadow, util-linux, openssh-client) already has.
base_suid=" /usr/bin/chage /usr/bin/chfn /usr/bin/chsh /usr/bin/expiry /usr/bin/gpasswd /usr/bin/mount /usr/bin/newgrp /usr/bin/passwd /usr/bin/ssh-agent /usr/bin/su /usr/bin/umount /usr/lib/openssh/ssh-keysign /usr/sbin/unix_chkpwd "
suid=$(find / -xdev -type f \( -perm -4000 -o -perm -2000 \) 2>/dev/null)
unexpected=
for f in $suid; do
    case "$base_suid" in *" $f "*) ;; *) unexpected="$unexpected $f" ;; esac
done
if [ -z "$unexpected" ]; then ok "no setuid or setgid file beyond base's"; else bad "unexpected setuid/setgid:$unexpected"; fi

exit $((fails > 0))
