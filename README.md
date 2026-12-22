# odoo-image

Odoo 20 images with addons baked in (platform blueprint §1.2/§1.4, PLAN P3). Built and published only by CI.

| Image | Target | Contents |
|---|---|---|
| `ghcr.io/bima-creative-tech/odoo` | `base` | `odoo:20.0` (digest-pinned) + `shared` + `platform` (athera) + `bctone` (BCTOne, new tenants only) + `assoc` (association modules, per tenant) + `jobrent` (service + equipment jobs, per tenant) addons + platform Python deps (`/opt/odoo/pylib`) |
| `ghcr.io/bima-creative-tech/odoo-pool` | `pool` | base + client addons of pool-a (`clients/expomedia`) |

Tags: push to `main` → `20.0-sha-<12>`; tag `vX.Y.Z` (must equal `VERSION`) → also `20.0-X.Y.Z`.
Instances pin `tag@digest` in the infra repo (deploy = PR, rollback = revert).

## Addons
`addons.lock` pins one commit of branch `20.0` per addon repo. To ship addon changes: merge them in the addon repo,
then open a PR here that bumps the commit. CI checks out the repos with read-only deploy keys
(`odoo-image-ci (ro)`), builds both targets, installs the full module set of each into a throw-away database
(`tools/smoke-test.sh`, `tools/modules-*.txt`), scans with Trivy and pushes only from `main`/tags.
Module tests run in the addon repos themselves (`odoo20-tests` workflows).

## Paths inside the image
- addons: `/opt/odoo/addons/{shared,platform,bctone,assoc,jobrent,clients/expomedia}` (not `/mnt/extra-addons`, which is a `VOLUME` in the official image)
- default `/etc/odoo/odoo.conf` sets `addons_path` only; each instance mounts its own config.
- runs as `odoo` (100:101); `PYTHONPATH=/opt/odoo/pylib`.

Never build or run test containers on the production VPS.
