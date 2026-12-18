# The base image is pinned by digest (the multi-arch index, so amd64 and arm64
# both resolve). Dependabot bumps it; do not replace it with a bare tag.
FROM python:3.14-slim@sha256:a2b82f3c48559aa0a8446d9af49826b6e2b2016f4cd2afabfe6013ec53729170

# Never try to write .pyc at runtime. The image runs as uid 1001 over a
# root-owned tree, so every attempt fails with EACCES, and each failed attempt
# names a unique temp file (<mod>.pyc.<id>). The kernel caches every such miss
# as a negative dentry charged to the container's memory cgroup: with an exec
# probe starting a fresh interpreter every 30s that grew kernel slab by
# ~2.5 MiB/h, without bound, and pushed the pod's working set to its limit.
ENV PYTHONDONTWRITEBYTECODE=1

RUN groupadd -g 1001 hleop && useradd -u 1001 -g hleop -m hleop

# Dependencies come from requirements.lock (exported from uv.lock, with hashes),
# never resolved at build time. --require-hashes makes pip refuse anything that
# is not byte-for-byte what the lock names; --no-deps keeps it to exactly that set.
# Regenerate after changing dependencies:
#   uv export --frozen --no-dev --no-emit-project --format requirements-txt -o requirements.lock
COPY requirements.lock /tmp/requirements.lock
RUN pip install --no-cache-dir --require-hashes --no-deps -r /tmp/requirements.lock \
    && rm /tmp/requirements.lock

# The operator itself is plain Python on PYTHONPATH: no build backend to fetch.
COPY src/hle_operator /app/hle_operator
# The slim base strips the stdlib's .pyc files; compile them (and the operator)
# at build time so no process recompiles asyncio & co. from source on start.
RUN python -m compileall -q -j0 /app /usr/local/lib/python3.14
ENV PYTHONPATH=/app

USER hleop

ENTRYPOINT ["python", "-m", "hle_operator"]
