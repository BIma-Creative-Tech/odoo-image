#!/usr/bin/env bash
# Smoke test of a built image: fresh throw-away DB, install the module set of an instance, stop.
#   tools/smoke-test.sh <image> <modules-file>
# CI only (GitHub-hosted runner) — never on the production VPS.
set -euo pipefail
image=${1:?usage: smoke-test.sh <image> <modules-file>}
modules=$(grep -v '^\s*#' "${2:?modules file}" | xargs | tr ' ' ',')
net=odoo-smoke
pw=$(head -c 32 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 32)
cleanup() { docker rm -f odoo-smoke-db >/dev/null 2>&1 || true; docker network rm "$net" >/dev/null 2>&1 || true; }
trap cleanup EXIT
docker network create --internal "$net" >/dev/null
docker run -d --name odoo-smoke-db --network "$net" -e POSTGRES_USER=odoo -e POSTGRES_PASSWORD="$pw" \
    -e POSTGRES_DB=postgres "${PG_IMAGE:?PG_IMAGE}" >/dev/null
for _ in $(seq 1 60); do docker exec odoo-smoke-db pg_isready -U odoo -d postgres >/dev/null 2>&1 && break; sleep 1; done
# Contract of the instances: non-root uid of the image, read-only root fs, no capabilities.
docker run --rm --network "$net" --read-only --tmpfs /tmp --tmpfs /var/lib/odoo:uid=100,gid=101 \
    --cap-drop ALL --security-opt no-new-privileges:true \
    -e HOST=odoo-smoke-db -e USER=odoo -e PASSWORD="$pw" \
    "$image" odoo -d smoke -i "$modules" --without-demo --stop-after-init --log-level=warn 2>&1 | tee "${RUNNER_TEMP:-/tmp}/smoke.log"
if grep -E ' (ERROR|CRITICAL) ' "${RUNNER_TEMP:-/tmp}/smoke.log"; then
    echo "smoke: ERROR/CRITICAL in install log" >&2; exit 1
fi
# Every requested module must be installed.
missing=$(docker exec odoo-smoke-db psql -U odoo -d smoke -Atc \
    "select m from unnest(string_to_array('$modules', ',')) m except select name from ir_module_module where state = 'installed'")
if [ -n "$missing" ]; then echo "smoke: not installed: $missing" >&2; exit 1; fi
echo "smoke OK: $(tr ',' '\n' <<<"$modules" | wc -l) modules installed in $image"
