# Odoo 20 images with addons baked in (platform blueprint §1.2/§1.4, PLAN P3). Built only in CI.
#   target base → ghcr.io/bima-creative-tech/odoo       : official odoo:20.0 (digest) + shared + platform (athera) + bctone + assoc + jobrent + pylib
#   target pool → ghcr.io/bima-creative-tech/odoo-pool  : base + client addons of pool-a (expomedia)
# addons/ is filled by CI from addons.lock (read-only deploy keys); it is not in git.
ARG ODOO_IMAGE=odoo:20.0-20261215@sha256:6db78f0b6876775dca62bd693b847e589b0c6b9c49ff5dea3a805c0f614d0655

FROM ${ODOO_IMAGE} AS base
USER root
# OS security updates published after the pinned upstream digest (Trivy gate: fixed HIGH/CRITICAL).
# hadolint ignore=DL3005
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get -y upgrade --no-install-recommends \
    && apt-get clean && rm -rf /var/lib/apt/lists/*
# Python deps of the platform modules missing from the official image (pure-Python wheels, pinned by hash).
# Separate --target + PYTHONPATH (as on 19, ADR 0015): h11 0.16 intentionally shadows the image's 0.14.
COPY addons/platform/requirements.txt /tmp/platform-requirements.txt
RUN python3 -m pip install --quiet --no-cache-dir --root-user-action=ignore --no-deps --no-compile \
        --require-hashes --only-binary=:all: --target /opt/odoo/pylib -r /tmp/platform-requirements.txt \
    && rm /tmp/platform-requirements.txt \
    && chmod -R a+rX,go-w /opt/odoo
COPY addons/shared /opt/odoo/addons/shared
COPY addons/platform /opt/odoo/addons/platform
# BCTOne product modules (odoo-addons-bctone, converted from athera-odoo-shared); for new BCTOne tenants only
COPY addons/bctone/addons /opt/odoo/addons/bctone
# BCTOne association modules (odoo-addons-bctone-assoc: bctone_assoc_* + client profiles); installed per tenant only
COPY addons/assoc/addons /opt/odoo/addons/assoc
# BCTOne service-with-equipment modules (odoo-addons-bctone-jobrent: bctone_jobrent* + client profiles); per tenant only
COPY addons/jobrent/addons /opt/odoo/addons/jobrent
COPY --chmod=0644 conf/odoo.base.conf /etc/odoo/odoo.conf
ENV PYTHONPATH=/opt/odoo/pylib
USER odoo

FROM base AS pool
USER root
COPY addons/clients/expomedia /opt/odoo/addons/clients/expomedia
COPY --chmod=0644 conf/odoo.pool.conf /etc/odoo/odoo.conf
USER odoo
