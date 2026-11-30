#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
unit=/etc/systemd/system/derper.service
binary=/usr/local/bin/derper
cert_dir=/etc/derper/certs
host=derp.dozy.top

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

deploy() {
    local cmd fragment tcp udp ext action=start
    [[ $(id -u) == 0 ]] || die 'Run as root: sudo bash install.sh'
    for cmd in systemctl tailscale ss curl install cmp grep; do
        command -v "$cmd" >/dev/null || die "Missing command: $cmd"
    done
    [[ -x $binary ]] || die "Missing executable: $binary"
    for ext in crt key; do
        [[ -r $cert_dir/$host.$ext && -s $cert_dir/$host.$ext ]] || die "Missing, unreadable or empty: $cert_dir/$host.$ext"
    done
    systemctl is-active --quiet tailscaled.service || die 'Start tailscaled and join the tailnet before installing.'
    tailscale status >/dev/null || die 'Tailscale is not connected. Check: tailscale status'

    # An existing service or mask may belong to an administrator, not this repo.
    if [[ -L $unit || -e $unit ]]; then
        [[ ! -L $unit && -f $unit ]] && grep -Fqx '# Managed by opvu/derper-builder' "$unit" || die "Refusing to overwrite $unit"
    fi
    fragment=$(systemctl show -p FragmentPath --value derper.service) || die 'Cannot query systemd.'
    [[ -z $fragment || $fragment == "$unit" ]] || die "Existing service found at $fragment; left untouched."

    if systemctl is-active --quiet derper.service; then
        [[ -f $unit ]] || die 'An existing derper service is running without its unit file; inspect it first.'
        if ! cmp -s "$repo_dir/derper.service" "$unit"; then action=restart; fi
    else
        tcp=$(ss -H -lnt 'sport = :8443')
        udp=$(ss -H -lun 'sport = :3478')
        [[ -z $tcp ]] || die 'TCP 8443 is in use. Inspect with: ss -lntp. No process was stopped.'
        [[ -z $udp ]] || die 'UDP 3478 is in use. Inspect with: ss -lunp. No process was stopped.'
    fi

    if ! cmp -s "$repo_dir/derper.service" "$unit"; then
        install -o root -g root -m 0644 "$repo_dir/derper.service" "$unit"
    fi
    systemctl daemon-reload
    systemctl "$action" derper.service || die 'Start failed. See: journalctl -u derper -n 30 --no-pager'
    local i
    for ((i=0; i<10; i++)); do
        if systemctl is-active --quiet derper.service && curl -q --noproxy '*' --resolve "$host:8443:127.0.0.1" \
            -fsS --max-time 2 "https://$host:8443/derp/probe" -o /dev/null; then
            systemctl enable derper.service
            printf 'derper is running and enabled. Local TLS probe OK: %s:8443\n' "$host"
            return 0
        fi
        sleep 1
    done
    die 'Local TLS probe failed. See: journalctl -u derper -n 30 --no-pager'
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then deploy; fi
