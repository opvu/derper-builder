# derper-builder

Run the existing `derp.dozy.top` relay as a systemd service on Ubuntu. It starts on boot, restarts on failure, and stays up after SSH disconnects. There is no build workflow or binary download.

## Install on the VPS

Use the VPS account that already has access to this private repository. For HTTPS credentials:

```sh
git clone https://github.com/opvu/derper-builder.git
cd derper-builder
sudo bash install.sh
```

For an SSH deploy key, use `git clone git@github.com:opvu/derper-builder.git` instead. If already cloned, run `git pull --ff-only` inside the checkout, then `sudo bash install.sh`. If already root, omit `sudo`.

The VPS needs `/usr/local/bin/derper`, a logged-in `tailscaled`, and the existing certificate links `/etc/derper/certs/derp.dozy.top.{crt,key}`. The relay uses the existing `/var/lib/derper/derper.key` and verifies clients through local Tailscale. Do not commit certificates, keys or credentials.

The installer checks for occupied ports and conflicting services, installs `derper.service`, and verifies local HTTPS before enabling it at boot. Rerunning with an unchanged, active service does not restart it. It does not modify nginx, certificates, firewalls or tailnet policy.

## Operate

```sh
systemctl status derper --no-pager
journalctl -u derper -n 30 --no-pager
```

After BT renews the manual certificate and updates its files, run `sudo systemctl restart derper`; derper reads the certificate at startup. To stop the relay and disable it at boot without removing its key or certificates, run `sudo systemctl disable --now derper`.

Public inbound rules must allow TCP 8443 (DERP/TLS) and UDP 3478 (STUN). Ports 80 and 443 remain available to nginx. A successful local probe doesn't test the public firewall or verify that a peer is relaying. Try `https://derp.dozy.top:8443/` from a different network, then configure the tailnet's custom `derpMap` with `HostName: derp.dozy.top` and `DERPPort: 8443`, keeping the official regions as fallback. See the [official deployment guide](https://tailscale.com/kb/1118/custom-derp-servers).

Open [the one-line policy snippet](derp-map-snippet.txt) on GitHub and use **Copy raw file**. In the [Tailscale policy editor](https://login.tailscale.com/admin/acls), if there is no `derpMap` yet, paste the line immediately after the outer opening `{`, before the existing settings. Its trailing comma is intentional. Do not replace the whole policy. If `derpMap` already exists, merge just the region into its `Regions` instead; do not overwrite an existing region `900`.
