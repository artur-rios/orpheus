# The docs site of Orpheus (the catalog's orpheus-docs, served at docs.artur-rios.tech/orpheus): the Hugo site in
# docs/site, built with a pinned Hugo release and served by static-web-server. It is the templates/site-hugo Dockerfile of
# yggdrasil, with the differences marked below. The repository has no other image, so this is the `Dockerfile` that
# yggdrasil's stacks/orpheus-docs.yml builds by default.
#
# The build arguments are the stack file's (templates/stacks/site.yml), which scripts/deploy.sh feeds:
#   PUBLIC_HOST, PUBLIC_PATH   the address the site is served at: Hugo's baseURL is https://<host><path>/ (just
#                    <path>/ when there is no host). The proxy does not strip the path, so the files are put under it
#                    too. The baseURL of docs/site/hugo.toml is only what `hugo server` uses: this overrides it.
#   HUGO_DIR         the Hugo site's directory. The stack file does not pass it, so the default is the site's own.
#   GIT_COMMIT, YGG_ENVIRONMENT   the commit and the environment this image is built for ({{ getenv
#                    "HUGO_GIT_COMMIT" }} and {{ getenv "HUGO_YGG_ENVIRONMENT" }} in a Hugo template: Hugo's getenv
#                    only allows names that start with HUGO_). The site does not read them today.
#
# Different from the template:
#   1. The theme (Docsy) is a Hugo module (docs/site/go.mod), not an npm package, so the build needs Go: the build
#      stage is the pinned golang image, with Hugo's own extended release (github.com/gohugoio/hugo) fetched by
#      version and checked against the release's checksum. The hugomods/hugo image this file used stopped at Hugo
#      0.165.0 (its last tag is from 2026-08), and Docsy 0.19 needs Hugo 0.173.1 or newer. Renovate follows the
#      version (the comment above it), not the checksums: when it moves Hugo, copy the sha256 of the release's two
#      linux archives (hugo_<version>_checksums.txt) into this file by hand. Hugo fetches the module from
#      proxy.golang.org (docs/site/hugo.toml) and go.sum pins its hash. Nothing in the site reads the git history
#      (no enableGitInfo), so .git is not in the build context.
#   2. Docsy compiles its SCSS with Dart Sass, which Hugo looks up as `sass` on the PATH; the image has none. The
#      standalone release is downloaded, checked against the checksum GitHub publishes for it, and put on the PATH,
#      as the Docs workflow did. The version below is the one Docsy v0.19.0 itself builds with (its package.json).
#   3. Docsy's Bootstrap and Font Awesome are npm packages (docs/site/package-lock.json). The build stage has no Node,
#      so a pinned Node image installs them (`npm ci`) and the Hugo stage takes the node_modules directory.
#   4. The site renders CHANGELOG.md and CONTRIBUTING.md from the repository's root (docs/site/hugo.toml mounts them),
#      so those two files are part of the context, which .dockerignore otherwise reduces to the site.
#   5. After Hugo, a RUN asserts what the site is for (the checks of the old Docs workflow): a home and a downloads page,
#      the changelog and contributing pages carrying their files, diagrams on at least 4 architecture pages, the
#      light/dark control and a pinned mermaid. A site that renders but is wrong fails the image build.
ARG HUGO_DIR=docs/site

FROM node:26.15.1-alpine3.24@sha256:dd6f241b9c59c6b93629e3b597f4581a834bce342b9834a68cd6cb264abe113f AS npm

ARG HUGO_DIR
WORKDIR /src/${HUGO_DIR}
COPY ${HUGO_DIR}/package.json ${HUGO_DIR}/package-lock.json ./
COPY ${HUGO_DIR}/packages/ packages/
RUN npm ci --no-audit --no-fund

FROM golang:1.27.5-bookworm@sha256:d545147393d9f53226bb60624f0f53a6173493c9d3eb456ec800e15b9152036e AS build

# renovate: datasource=github-releases depName=gohugoio/hugo
ARG HUGO_VERSION=v0.174.0
ARG HUGO_SHA256_AMD64=39c0e752107a8c38249cc44d5202c702b449a691619f977c4d011bec052c8d02
ARG HUGO_SHA256_ARM64=403364b52817f753c4e14915b3f847e6ec4ece5c8628b21b8801c0cf1f7c7048
ARG TARGETARCH
RUN set -eu; \
    case "$TARGETARCH" in \
        amd64) sha256=$HUGO_SHA256_AMD64 ;; \
        arm64) sha256=$HUGO_SHA256_ARM64 ;; \
        *) echo "no pinned Hugo build for $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    curl --fail --silent --show-error --location --retry 3 -o /tmp/hugo.tar.gz \
        "https://github.com/gohugoio/hugo/releases/download/${HUGO_VERSION}/hugo_extended_${HUGO_VERSION#v}_linux-${TARGETARCH}.tar.gz"; \
    echo "$sha256  /tmp/hugo.tar.gz" | sha256sum --check --strict -; \
    tar -xzf /tmp/hugo.tar.gz -C /usr/local/bin hugo; \
    rm /tmp/hugo.tar.gz; \
    hugo version

# Renovate follows the version below (the comment under this one), but not the checksum: when it moves the version,
# copy the sha256 of dart-sass-<version>-linux-x64.tar.gz from the release page into the ADD by hand.
# renovate: datasource=github-releases depName=sass/dart-sass
ARG DART_SASS_VERSION=1.109.0
ADD --checksum=sha256:0dfa237edc701f59aaaf2799a649ae7cf8f216b05b15fd52dc980fd2ab2910e8 \
    https://github.com/sass/dart-sass/releases/download/${DART_SASS_VERSION}/dart-sass-${DART_SASS_VERSION}-linux-x64.tar.gz \
    /tmp/dart-sass.tar.gz
RUN tar -xzf /tmp/dart-sass.tar.gz --no-same-owner -C /opt && rm /tmp/dart-sass.tar.gz
ENV PATH="/opt/dart-sass:${PATH}"

ARG HUGO_DIR
WORKDIR /src
COPY . .
COPY --from=npm /src/${HUGO_DIR}/node_modules/ ${HUGO_DIR}/node_modules/

ARG PUBLIC_HOST=
ARG PUBLIC_PATH=
ARG GIT_COMMIT=
ARG YGG_ENVIRONMENT=
ENV HUGO_GIT_COMMIT=${GIT_COMMIT} \
    HUGO_YGG_ENVIRONMENT=${YGG_ENVIRONMENT}

RUN set -eu; \
    cd "$HUGO_DIR"; \
    if [ -n "$PUBLIC_HOST" ]; then base="https://$PUBLIC_HOST$PUBLIC_PATH/"; else base="$PUBLIC_PATH/"; fi; \
    hugo --environment production --minify --gc --baseURL "$base" --destination /out

# A page that renders as an empty shell still exits zero, so the things this site is actually for are checked rather
# than assumed, against what Hugo wrote: the checks of the old Docs workflow. A failing one fails the image build.
RUN <<'CHECKS'
set -eu
fail() { echo "Dockerfile: the docs site is wrong: $*" >&2; exit 1; }
cd /out

test -f index.html           || fail "no home page"
test -f downloads/index.html || fail "no downloads page"

# Rendered from the repository root's own files, not from copies.
grep -q 'Keep a Changelog' docs/changelog/index.html ||
  fail "the changelog page does not carry CHANGELOG.md"
grep -q 'The Android signing key' docs/contributing/index.html ||
  fail "the contributing page does not carry CONTRIBUTING.md"

# Quote-agnostic, and only the rendered pages. --minify strips the quotes from attribute values, so a pattern written
# as class="mermaid matches an unminified build and misses everything in a minified one.
diagrams=$(grep -rlE 'class="?mermaid' docs/architecture --include=index.html | grep -v '/_print/' | wc -l)
[ "$diagrams" -ge 4 ] ||
  fail "expected diagrams on at least 4 architecture pages, found $diagrams"

grep -q 'td-light-dark-menu' index.html ||
  fail "the light/dark control is not rendered"

grep -q 'mermaid@11' docs/architecture/index.html ||
  fail "mermaid is not pinned to the expected major version"

echo "Home, downloads, changelog, contributing, $diagrams diagram pages, the theme control, and a pinned mermaid."
CHECKS

FROM joseluisq/static-web-server:2.44.4@sha256:9816c7236b4ff2b591f0866870943efd56887803bf6fd4e7d7195790933b58d9

# Declared again: an argument lives in the stage that declares it.
ARG PUBLIC_PATH=
ARG GIT_COMMIT=
ARG YGG_ENVIRONMENT=

# The server has no shell, so nothing is run here: the site is copied under its path, and /healthz is a file of
# its own at the root. Port 8080, a numeric non-root user.
COPY --from=build /out/ /public${PUBLIC_PATH}/
COPY <<EOF /public/healthz
ok
EOF

# Hugo writes 404.html at the site's root (under the path): an address the site does not have is a 404.
ENV SERVER_PORT=8080 \
    SERVER_ROOT=/public \
    SERVER_ERROR_PAGE_404=/public${PUBLIC_PATH}/404.html

LABEL org.opencontainers.image.revision="${GIT_COMMIT}" \
      yggdrasil.built-for="${YGG_ENVIRONMENT}"

USER 65532:65532
EXPOSE 8080
