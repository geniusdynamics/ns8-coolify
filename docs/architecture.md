# Architecture

`ns8-coolify` runs a [Coolify](https://coolify.io/) instance on NethServer 8.
Everything runs rootless, as the module user, inside one Podman pod.

## Containers

| Container | Image | Role |
| :--- | :--- | :--- |
| `coolify-app` | `ghcr.io/coollabsio/coolify` | Web UI, API, queue workers, realtime (Reverb) and terminal WebSocket |
| `postgres-app` | `docker.io/postgres` | Coolify's own database (config, users, deployed resources) |
| `redis-app` | `docker.io/redis` | Cache and queue backend |

The three containers share the `coolify` pod network namespace. The pod
publishes three ports on the node loopback only:

| Port | Used for |
| :--- | :--- |
| `CLIENT_TCP_PORT` | Dashboard and API (container port 8080) |
| `SOCKET_TCP_PORT` | Realtime / Reverb (6001) |
| `WEBSOCKET_TCP_PORT` | Terminal WebSocket (6002) |

The ports come from NS8 (`org.nethserver.tcp-ports-demand=3`), so two
instances (`coolify1`, `coolify2`) never collide.

## Exposure

No port is public. The node Traefik publishes three routes per instance,
all named after `MODULE_ID`:

- `https://<host>/` -> dashboard
- `https://socket.<host>/` -> realtime
- `https://websocket.<host>/` -> terminal

TLS is terminated by NS8 Traefik (`lets_encrypt` optional). The dashboard
does not listen on a public interface.

## State

All state lives in the module user's home (`/home/<module_id>`), and
`imageroot/etc/state-include.conf` decides what a backup saves:

| Path | Content |
| :--- | :--- |
| `coolify.env` | Coolify settings rendered from the configuration (0600) |
| `database.env`, `redis.env`, `coolify-db.env` | Database credentials (0600) |
| `coolify.pg_dump` | Cold PostgreSQL dump written by `module-dump-state` |
| `volumes/coolify-*` | Application data, SSH keys of managed servers, backups, images |

Secrets are never written to Redis or passed on an `ExecStart` command line.

## Update and restore

Coolify's own migrations run at container start. Module-level changes are
versioned scripts in `imageroot/update-module.d/`, run once per update.
Restore first loads `coolify.pg_dump` into a fresh PostgreSQL, then starts the
services; releases up to 1.8.0 have no dump and restore an empty database,
which Coolify re-initializes.

## Security model

- Rootless podman (`org.nethserver.rootfull=0`), one Linux user per instance.
- Every internal port is bound to `127.0.0.1`.
- The module only requests `traefik@node:routeadm`.
- Coolify reaches managed servers with the keys stored in its own SSH volume;
  the module does not manage host SSH keys.
