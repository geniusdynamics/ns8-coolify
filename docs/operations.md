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

## Local hosting and routing

`enable_local_hosting` mounts this instance's Podman socket in Coolify, so it
can deploy containers on the same node. It is off by default; the socket is
enabled only while the toggle is on.

The module reserves a fourth TCP port for Coolify's proxy
(`proxy_tcp_port` in `get-configuration`). Coolify's proxy cannot bind 80/443
here: a rootless user cannot open privileged ports on the node and NS8 Traefik
already owns them. To publish a Coolify app:

1. Enable local hosting. On every configure the module patches the Coolify
   proxy compose (`/data/coolify/proxy/docker-compose.yml` inside the app
   container): the HTTP entrypoint is published on
   `127.0.0.1:<proxy_tcp_port>:80` and the 443 and 8080 mappings are dropped,
   because NS8 Traefik terminates TLS and owns the public ports. The proxy is
   recreated through the Podman socket when it runs.
2. In NS8, create an HTTP route for the app domain pointing to
   `http://127.0.0.1:<proxy_tcp_port>` (Sites page, with Let's Encrypt).
3. The Coolify proxy matches the domain and forwards to the app container.

If Coolify regenerates its proxy configuration (a reset or a save in
*Servers > Proxy*), configure the module again: the patch is idempotent and
re-applies the ports.

Keep the proxy bound to `127.0.0.1`: NS8 Traefik is the only public entry.
