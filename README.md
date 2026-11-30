# derper-builder

Build the official Tailscale `derper` for an x86_64 Linux VPS without installing Go on the VPS. The source is pinned to the commit behind [Tailscale v1.104.7](https://github.com/tailscale/tailscale/releases/tag/v1.104.7), `cbc74fe48ef1b1649f69a4d9a602319427e25102`.

## Download

1. Open **Actions** and select **Build derper**. Pushing the workflow to `main` starts the first build. To build it again, select **Run workflow**.
2. Open a successful run and download `derper-1.104.7-linux-amd64` under **Artifacts**. Artifacts expire after 14 days; rerun the workflow for a fresh download.
3. Extract the ZIP. It contains `derper` and `SHA256SUMS`. Upload both files to the same directory on the VPS, then run `sha256sum -c SHA256SUMS` there. Expect `derper: OK`.
4. Install the verified binary with `sudo install -m 0755 derper /usr/local/bin/derper`. Run `/usr/local/bin/derper -h` to check the installation without starting the server.

This workflow does not connect to the VPS or start a relay. Keep certificates, private keys and Tailscale credentials off this repository. When upgrading the VPS daemon, update the pinned source revision and artifact version before rebuilding for `--verify-clients`; see [upstream deployment guidance](https://github.com/tailscale/tailscale/tree/main/cmd/derper).
