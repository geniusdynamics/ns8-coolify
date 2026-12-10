#!/bin/bash

#
# Copyright (C) 2023 Nethesis S.r.l.
# SPDX-License-Identifier: GPL-3.0-or-later
#

# Terminate on error
set -e

# Prepare variables for later use
images=()
# The image will be pushed to GitHub container registry
repobase="${REPOBASE:-ghcr.io/geniusdynamics}"
# Configure the image name
reponame="coolify"
# Node.js 25+ no longer ships Corepack, install it from npm
# renovate: datasource=npm packageName=corepack
corepack_version=0.36.0
# renovate: datasource=docker packageName=ghcr.io/coollabsio/coolify
COOLIFY_VERSION=4.7.10
# renovate: datasource=docker packageName=docker.io/postgres
POSTGRES_VERSION=15.20-alpine3.24
# renovate: datasource=docker packageName=docker.io/redis
REDIS_VERSION=7.4.12-alpine3.22
# Coolify 4.4+ runs the realtime server (Laravel Reverb, port 6001) and the
# terminal server (port 6002) inside the coolify container: the separate
# coolify-realtime (soketi) image is gone. Upstream docker-compose.yml of
# v4.7.5 still uses postgres:15-alpine and redis:7-alpine, so the PostgreSQL
# and Redis majors stay the same and no data migration is needed.
# Create a new empty container image
container=$(buildah from scratch)

# Reuse existing nodebuilder-coolify container, to speed up builds
if ! buildah containers --format "{{.ContainerName}}" | grep -q nodebuilder-coolify; then
	echo "Pulling NodeJS runtime..."
	buildah from --name nodebuilder-coolify -v "${PWD}:/usr/src:Z" docker.io/library/node:26.13.0-slim
	buildah run nodebuilder-coolify sh -c "npm install -g corepack@${corepack_version} && corepack enable"
fi

echo "Build static UI files with node..."
buildah run \
	--workingdir=/usr/src/ui \
	--env="NODE_OPTIONS=--openssl-legacy-provider" \
	nodebuilder-coolify \
	sh -c "yarn install && yarn build"

# Add imageroot directory to the container image
buildah add "${container}" imageroot /imageroot
buildah add "${container}" ui/dist /ui
# Setup the entrypoint, ask to reserve one TCP port with the label and set a rootless container
# Select you image(s) with the label org.nethserver.images
# ghcr.io/xxxxx is the GitHub container registry or your own registry or docker.io for Docker Hub
# The image tag is set to latest by default, but can be overridden with the IMAGETAG environment variable
# --label="org.nethserver.images=docker.io/mariadb:10.11.5 docker.io/roundcube/roundcubemail:1.6.4-apache"
# rootfull=0 === rootless container
# tcp-ports-demand=1 number of tcp Port to reserve , 1 is the minimum, can be udp or tcp
buildah config --entrypoint=/ \
	--label="org.nethserver.authorizations=traefik@node:routeadm" \
	--label="org.nethserver.tcp-ports-demand=3" \
	--label="org.nethserver.rootfull=0" \
	--label="org.nethserver.min-core=3.0.0" \
	--label="org.nethserver.images=ghcr.io/coollabsio/coolify:${COOLIFY_VERSION} docker.io/postgres:${POSTGRES_VERSION} docker.io/redis:${REDIS_VERSION}" \
	"${container}"
# Commit the image
buildah commit "${container}" "${repobase}/${reponame}"

# Append the image URL to the images array
images+=("${repobase}/${reponame}")

#
# NOTICE:
#
# It is possible to build and publish multiple images.
#
# 1. create another buildah container
# 2. add things to it and commit it
# 3. append the image url to the images array
#

#
# Setup CI when pushing to Github.
# Warning! docker::// protocol expects lowercase letters (,,)
if [[ -n "${CI}" ]]; then
	# Set output value for Github Actions
	printf "images=%s\n" "${images[*],,}" >>"${GITHUB_OUTPUT}"
else
	# Just print info for manual push
	printf "Publish the images with:\n\n"
	for image in "${images[@],,}"; do printf "  buildah push %s docker://%s:%s\n" "${image}" "${image}" "${IMAGETAG:-latest}"; done
	printf "\n"
fi
