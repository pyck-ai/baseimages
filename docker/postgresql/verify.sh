#!/bin/sh
# Verifies the assembled postgresql image, run INSIDE the image as its
# default user. The image ships /bin/sh and only the busybox applets
# docker-entrypoint.sh needs (sh, id, mktemp, rm; see the Dockerfile). This
# script needs a few more (printenv, grep, cat, sleep) that the server never
# uses, so the image does not carry them. Invoked as:
#   docker run --rm --env-file buildargs.conf -e TARGET=postgresql \
#     -v $PWD/docker/postgresql/verify.sh:/verify.sh:ro --entrypoint /bin/sh \
#     <ref> /verify.sh
#
# CI's verify-image action (pyck-ai/github-actions verify-image/run.sh) runs
# it against the shipped image first and, when that fails, once more against
# a derived image with busybox's /bin added. The check below makes the first
# run stop with one line naming the missing tools instead of printing FAIL
# lines for checks that never ran. Locally, add busybox the same way:
#   printf 'FROM <ref>\nCOPY --from=busybox:musl /bin /bin\n' | docker build -q -

fails=0
ok()  { echo "ok   $*"; }
bad() { echo "FAIL $*"; fails=$((fails + 1)); }

# Tools this script calls beyond the entrypoint's applets. Without them every
# check below would fail for the wrong reason, so stop at once; verify-image
# then retries with busybox added.
missing_tools=
for t in printenv grep cat sleep; do
	command -v "$t" >/dev/null 2>&1 || missing_tools="$missing_tools $t"
done
if [ -n "$missing_tools" ]; then
	echo "skip: not in this image, needed only by verify.sh:$missing_tools"
	exit 2
fi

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

# Real end-to-end check: runs the actual entrypoint against a fresh, empty
# PGDATA (forcing the initdb path), waits for it to accept connections, then
# runs a real query over TCP with the password it was initialized with.
initializes_and_serves() {
	export POSTGRES_PASSWORD=verify
	export POSTGRES_DB=verifydb

	# No /tmp in this scratch-based image (never provisioned — nothing in the
	# entrypoint needs one), so the verify log goes next to PGDATA instead.
	logfile=/var/lib/postgresql/pg-verify.log

	/usr/local/bin/docker-entrypoint.sh postgres >"$logfile" 2>&1 &
	pid=$!

	i=0
	while [ "$i" -lt 20 ]; do
		if pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1; then
			break
		fi
		i=$((i + 1))
		sleep 1
	done

	if ! pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1; then
		cat "$logfile" >&2
		kill "$pid" 2>/dev/null
		return 1
	fi

	if ! PGPASSWORD=verify psql -h 127.0.0.1 -U postgres -d verifydb -tAc 'select 1' 2>>"$logfile" | grep -qF 1; then
		cat "$logfile" >&2
		kill "$pid" 2>/dev/null
		return 1
	fi

	kill "$pid" 2>/dev/null
	wait "$pid" 2>/dev/null
	return 0
}

check_user 1001
check_workdir /var/lib/postgresql
check_env PGDATA /var/lib/postgresql/data
check_cmd postgres initdb pg_ctl pg_isready psql pg_dump

if initializes_and_serves; then
	ok "initializes PGDATA and accepts a real query over TCP"
else
	bad "initializes PGDATA and accepts a real query over TCP"
fi

exit $((fails > 0))
