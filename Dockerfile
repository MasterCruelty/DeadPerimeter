# Dead Perimeter: exports the Godot web build and serves it with nginx.
#
#   docker build -t dead-perimeter .
#   docker run --rm -p 8080:80 dead-perimeter      # http://localhost:8080
#
# The first build downloads the Godot export templates (about 1.3 GB);
# later builds reuse that layer.

# ─────────────────────────── godot ──────────────────────────
FROM debian:bookworm-slim AS godot
ARG GODOT_VERSION=4.7.1
# From SHA512-SUMS.txt of the 4.7.1-stable release.
ARG GODOT_SHA512=4ccdab7a48eeccbe8819a2fc1f6262f8d72065d98601bcb3743fcbd7ebd39f373758a788ee3293a05ec5b2c48538266c437404312e372225cd2df273945a2de9
ARG TEMPLATES_SHA512=afcc83d8d3d298038f19c58744a0d660fa75dd4baa33cb55d1011bb2565a2a8c2381728924564cb909e37c205a23f21b521b23bd057993afd43ae4da0b2f9d47
RUN apt-get update \
 && apt-get install -y --no-install-recommends bash ca-certificates curl libfontconfig1 python3 unzip \
 && rm -rf /var/lib/apt/lists/*
RUN set -eu; \
    base="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"; \
    dest="/root/.local/share/godot/export_templates/${GODOT_VERSION}.stable"; \
    mkdir -p "$dest"; cd /tmp; \
    curl -fsSL -o godot.zip "$base/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"; \
    echo "${GODOT_SHA512}  godot.zip" | sha512sum -c -; \
    unzip -q godot.zip; \
    mv "Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot; \
    curl -fsSL -o templates.tpz "$base/Godot_v${GODOT_VERSION}-stable_export_templates.tpz"; \
    echo "${TEMPLATES_SHA512}  templates.tpz" | sha512sum -c -; \
    unzip -q -j templates.tpz templates/version.txt templates/web_nothreads_release.zip templates/web_nothreads_debug.zip -d "$dest"; \
    rm godot.zip templates.tpz

# ─────────────────────────── build ──────────────────────────
FROM godot AS build
WORKDIR /app
COPY godot ./godot
COPY tools/export-web.sh ./tools/export-web.sh
RUN tools/export-web.sh dist

# ─────────────────────────── prod (default) ─────────────────
FROM nginx:1.27-alpine AS prod
LABEL org.opencontainers.image.title="Dead Perimeter"
LABEL org.opencontainers.image.description="2D zombie siege survival game (Godot, web build)"
LABEL org.opencontainers.image.licenses="MIT"
LABEL org.opencontainers.image.source="https://github.com/MasterCruelty/DeadPerimeter"

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1/ >/dev/null 2>&1 || exit 1

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
