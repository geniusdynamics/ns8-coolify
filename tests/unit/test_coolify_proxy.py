#
# Copyright (C) 2026 Genius Dynamics
# SPDX-License-Identifier: GPL-3.0-or-later
#

"""Unit tests of the Coolify proxy rewrite (imageroot/pypkg/coolify_proxy.py).

Run from the repository root, without a node:

    python3 -m unittest discover -s tests/unit -v
"""

import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
PYPKG = os.path.join(HERE, "..", "..", "imageroot", "pypkg")
sys.path.insert(0, PYPKG)

import coolify_proxy  # noqa: E402

COMPOSE = """services:
  traefik:
    image: traefik:v3.8
    ports:
      - "80:80"
      - "443:443"
      - "443:443/udp"
      - "8080:8080"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
"""


class RewritePorts(unittest.TestCase):
    def test_http_is_published_on_the_reserved_port(self):
        text, changed = coolify_proxy.rewrite_ports(COMPOSE, 20042)
        self.assertTrue(changed)
        self.assertIn('- "127.0.0.1:20042:80"', text)
        self.assertNotIn('"80:80"', text)

    def test_tls_and_dashboard_mappings_are_dropped(self):
        text, _ = coolify_proxy.rewrite_ports(COMPOSE, 20042)
        self.assertNotIn("443", text)
        self.assertNotIn("8080", text)

    def test_other_content_is_kept(self):
        text, _ = coolify_proxy.rewrite_ports(COMPOSE, 20042)
        self.assertIn("image: traefik:v3.8", text)
        self.assertIn("- /var/run/docker.sock:/var/run/docker.sock:ro", text)

    def test_idempotent(self):
        once, _ = coolify_proxy.rewrite_ports(COMPOSE, 20042)
        twice, changed = coolify_proxy.rewrite_ports(once, 20042)
        self.assertFalse(changed)
        self.assertEqual(once, twice)

    def test_port_change_rewrites_again(self):
        once, _ = coolify_proxy.rewrite_ports(COMPOSE, 20042)
        twice, changed = coolify_proxy.rewrite_ports(once, 20043)
        self.assertTrue(changed)
        self.assertIn("127.0.0.1:20043:80", twice)

    def test_inline_list_is_left_alone(self):
        text = 'services:\n  traefik:\n    ports: ["80:80"]\n'
        new, changed = coolify_proxy.rewrite_ports(text, 20042)
        self.assertFalse(changed)
        self.assertEqual(text, new)


if __name__ == "__main__":
    unittest.main()
