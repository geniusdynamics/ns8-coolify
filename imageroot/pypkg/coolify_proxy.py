#
# Copyright (C) 2026 Genius Dynamics
# SPDX-License-Identifier: GPL-3.0-or-later
#

"""Rewrite the published ports of the Coolify proxy.

Coolify generates /data/coolify/proxy/docker-compose.yml with the Traefik
proxy published on 80, 443 and 8080. A rootless module user cannot bind
80/443 on the node (ip_unprivileged_port_start is 1024) and NS8 Traefik owns
them, so local hosting publishes the HTTP entrypoint on the reserved high port
instead, and drops the TLS and dashboard mappings that cannot bind: NS8
Traefik terminates TLS and routes to the high port.
"""

import re

# Path of the proxy compose file inside the coolify-app container
COMPOSE = "/data/coolify/proxy/docker-compose.yml"

HTTP_PORT = re.compile(r"^([0-9.:]+:)?80$")  # any host mapping to container port 80
OTHER_PORT = re.compile(r"^([0-9.:]+:)?(443:443(/udp)?|8080:8080)$")


def rewrite_ports(text, port):
    """Publish 80 on 127.0.0.1:<port>, drop 443, 443/udp and 8080.

    Returns (new_text, changed). Only the block form of the ports list is
    handled; an inline list is left untouched and reported as unchanged.
    """
    out = []
    changed = False
    in_ports = False
    for line in text.splitlines():
        stripped = line.strip()
        if re.match(r"^\s*ports:\s*$", line):
            in_ports = True
            out.append(line)
            continue
        if in_ports and stripped.startswith("-"):
            value = stripped[1:].strip().strip('"').strip("'")
            if HTTP_PORT.match(value):
                indent = line[: len(line) - len(line.lstrip())]
                new_line = f'{indent}- "127.0.0.1:{port}:80"'
                if line != new_line:
                    changed = True
                out.append(new_line)
                continue
            if OTHER_PORT.match(value):
                changed = True
                continue
            out.append(line)
            continue
        if in_ports and stripped and not stripped.startswith("#"):
            in_ports = False
        out.append(line)
    new_text = "\n".join(out)
    if text.endswith("\n"):
        new_text += "\n"
    return new_text, changed
