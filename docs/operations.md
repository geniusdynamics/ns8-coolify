# Operations

## Install and configure

```bash
add-module ghcr.io/geniusdynamics/coolify:latest 1
api-cli run module/coolify1/configure-module --data '{
  "host": "coolify.example.org",
  "http2https": true,
  "lets_encrypt": true,
  "ssh_host_key_checking": "enforce"
}'
```

| Field | Meaning |
| :--- | :--- |
| `host` | Public host name of the dashboard |
| `http2https` | Redirect HTTP to HTTPS |
| `lets_encrypt` | Obtain the certificate through NS8 Traefik |
| `ssh_host_key_checking` | Coolify SSH policy for managed servers: `warn`, `enforce` or `off` |

The first Coolify sign-up is the administrator account. Coolify opens a
short registration window after start; if it has expired, restart the app
service and complete the sign-up:

```bash
runagent -m coolify1 systemctl --user restart coolify-app.service
```

## Update

Updates arrive through the Software Center like any NS8 module. Before a
manual update, take a backup: the module dumps PostgreSQL in
`module-dump-state`.

## Backup and restore

Enable the instance in the cluster backup. The backup contains the env files,
the PostgreSQL dump and the Coolify volumes (see `architecture.md`). Restore
replaces the instance and reloads the dump; after a restore, check the
Coolify dashboard and sign in once.

## Troubleshooting

```bash
runagent -m coolify1 systemctl --user status coolify coolify-app
runagent -m coolify1 podman ps -a
runagent -m coolify1 podman logs coolify-app --tail 100
journalctl --user -M coolify1@ -u coolify-app -n 100
```

Ports: the dashboard, realtime and terminal ports are allocated by NS8 and
stored in `environment`; do not hardcode them.

## Local server in Coolify

Coolify can manage servers over SSH. To add the node itself as a server, use
Coolify's UI ("Servers → Add Server") with the credentials of your SSH access
manager. The module does not manage host SSH keys on purpose: that belongs to
the access manager and to the administrator.

## OIDC

Coolify's authentication settings are configured in its UI. When connecting an
NS8 identity provider, use the callback URLs shown on the Settings page and the
`openid email profile` scopes; the module never writes Coolify's database
directly.
