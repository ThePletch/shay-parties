# syntax=docker/dockerfile:1
# BuildKit cache mounts speed up CI/production rebuilds; enable with DOCKER_BUILDKIT=1 (default in Buildx).
ARG RUBY_NODE_IMAGE=timbru31/ruby-node:3.4-slim-26@sha256:7bbe240e06487161faeeb3551654a3759d69319fe5c9875428baeb4cf19ce102
ARG BUN_IMAGE=oven/bun:1.5.0@sha256:01967713f1169462f5d7a800801b3371a1061262bb44b9425a9049cee5d8eed8

FROM ${BUN_IMAGE} AS bun

FROM ${RUBY_NODE_IMAGE} AS baseline

WORKDIR /usr/src/app

COPY --from=bun /usr/local/bin/bun /usr/local/bin/bun

# delete old nodesource, which doesn't get updated upon key refresh and still tries to use SHA1
RUN rm -f /etc/apt/sources.list.d/nodesource.list \
  && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
    | gpg --dearmor -o /usr/share/keyrings/nodesource.gpg \
  && apt-get update \
  && apt-get install -y --no-install-recommends libpq-dev \
  && rm -rf /var/lib/apt/lists/* \
  && gem install bundler -v 4.0.3 --no-document \
  && bundle config set path 'vendor/bundle'

# Stage that configures necessary components for installing/building dependencies
FROM baseline AS server
ARG ENVIRONMENT=development
ENV RAILS_ENV=${ENVIRONMENT}
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    build-essential \
    imagemagick \
    libffi-dev \
    # psych (Ruby 3.4+) needs yaml.h from libyaml
    libyaml-dev \
    # needed for certain rust native extensions
    libclang-dev \
    vim \
  && rm -rf /var/lib/apt/lists/*
RUN bundle config set with ${ENVIRONMENT}
RUN bundle config build.ffi --enable-system-libffi
COPY Gemfile Gemfile.lock ./
RUN --mount=type=cache,id=bundler-${TARGETARCH},target=/usr/src/app/vendor/cache \
    bundle config set --local cache_path vendor/cache && \
    bundle install
COPY package.json bun.lock ./
RUN --mount=type=cache,id=bun-${TARGETARCH},target=/root/.bun/install/cache \
    bun install --frozen-lockfile
ARG PORT
ENV PORT=${PORT}
COPY . .
CMD bundle exec rails server -b :: -p $PORT

FROM server AS test
RUN apt-get update \
  && apt-get install -y --no-install-recommends chromium fonts-liberation \
  && rm -rf /var/lib/apt/lists/*
ENV CHROME_PATH=/usr/bin/chromium
ENV BROWSER_PATH=/usr/bin/chromium
CMD ["bundle", "exec", "rspec"]

# ==== DEPLOYABLE CONTAINER STAGES ====

# Compile production assets and drop install-only artifacts before the runtime image.
FROM server AS server-shrinkwrapped
RUN --mount=type=secret,id=CREDENTIALS_KEY,env=RAILS_MASTER_KEY \
    bundle exec rails assets:precompile \
  && rm -rf node_modules \
  && bundle clean --force

# Production ECS image: runtime libraries and application artifacts only.
FROM ${RUBY_NODE_IMAGE} AS runtime
WORKDIR /usr/src/app
RUN rm -f /etc/apt/sources.list.d/nodesource.list \
  && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
    | gpg --dearmor -o /usr/share/keyrings/nodesource.gpg \
  && apt-get update \
  && apt-get install -y --no-install-recommends \
    libpq5 \
    libffi8 \
    libyaml-0-2 \
    vim \
  && apt-get purge -y --auto-remove nodejs libffi-dev \
  && rm -rf /var/lib/apt/lists/* \
  && gem install bundler -v 4.0.3 --no-document
ARG ENVIRONMENT=production
ENV RAILS_ENV=${ENVIRONMENT}
ENV BUNDLE_PATH=/usr/src/app/vendor/bundle
ARG PORT=3030
ENV PORT=${PORT}
COPY --from=server-shrinkwrapped /usr/src/app /usr/src/app
CMD bundle exec rails server -b :: -p $PORT

# ==== LOCAL DEVELOPMENT CONTAINER STAGES ====

# Sidecar container that installs bundled gems
FROM server AS bundle-installer
CMD ["bundle", "install"]

# Sidecar container that installs bun packages (local dev; compose mounts node_modules volume)
FROM server AS bun-installer
CMD ["bun", "install"]

# Sidecar container that runs pending migrations
FROM server AS db-migrater

CMD ["bundle", "exec", "rails", "db:migrate"]
