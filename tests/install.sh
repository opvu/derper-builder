#!/usr/bin/env bash
set -euo pipefail

source "$(dirname -- "${BASH_SOURCE[0]}")/../install.sh"
test_dir=$(mktemp -d)
cert_dir=$test_dir
binary=$BASH
unit=$test_dir/derper.service
trace=$test_dir/calls
cleanup() {
    rm -f -- "$trace" "$unit" "$cert_dir/$host.crt" "$cert_dir/$host.key"
    rmdir -- "$test_dir"
}
trap cleanup EXIT

# Only exercise the installer's decisions. Never call the host service manager.
id() { printf '0\n'; }
tailscale() { [[ $1 == status && $scenario != offline ]]; }
ss() {
    if [[ $scenario == busy-tcp && $* == *8443* || $scenario == busy-udp && $* == *3478* ]]; then
        printf 'occupied\n'
    fi
}
install() { cp -- "$repo_dir/derper.service" "$unit"; }
sleep() { :; }
curl() {
    [[ $* == *"--resolve $host:8443:127.0.0.1"* && $* == *"https://$host:8443/derp/probe"* && $scenario != bad-tls ]]
}
systemctl() {
    printf '%s\n' "$*" >> "$trace"
    case $1 in
        show) if [[ $scenario == vendor ]]; then printf '/usr/lib/systemd/system/derper.service\n'; fi ;;
        is-active) [[ $3 == tailscaled.service || $running == yes ]] ;;
        start|restart) running=yes ;;
        daemon-reload|enable) : ;;
        *) return 1 ;;
    esac
}

run_case() {
    local scenario=$1 expected=$2 running=no rc=0
    : > "$trace"
    rm -f -- "$unit" "$cert_dir/$host.key"
    cp -- "$repo_dir/derper.service" "$cert_dir/$host.crt"
    if [[ $scenario != missing-cert ]]; then cp -- "$cert_dir/$host.crt" "$cert_dir/$host.key"; fi
    case $scenario in
        foreign) printf 'existing administrator unit\n' > "$unit" ;;
        unchanged|changed)
            running=yes
            cp -- "$repo_dir/derper.service" "$unit"
            if [[ $scenario == changed ]]; then printf '# older copy\n' >> "$unit"; fi ;;
    esac

    set +e
    (set -e; deploy) >/dev/null 2>&1
    rc=$?
    set -e
    if [[ $expected == fail ]]; then
        [[ $rc != 0 ]] && ! grep -q '^enable ' "$trace" || die "unexpected success or enable: $scenario"
        if [[ $scenario == foreign ]]; then grep -qx 'existing administrator unit' "$unit" || die 'foreign unit overwritten'; fi
        if [[ $scenario != bad-tls ]]; then
            ! grep -Eq '^(start|restart|daemon-reload)' "$trace" || die "unexpected mutation: $scenario"
        fi
    else
        [[ $rc == 0 ]] || die "unexpected installer failure: $scenario"
        cmp -s "$unit" "$repo_dir/derper.service" || die 'unit mismatch'
        grep -qx "$expected derper.service" "$trace" || die "wrong action: $scenario"
        grep -qx 'enable derper.service' "$trace" || die 'not enabled'
        if [[ $scenario == unchanged ]]; then ! grep -q '^restart ' "$trace" || die 'unnecessary restart'; fi
    fi
    printf 'PASS %s\n' "$scenario"
}
run_case fresh start
run_case unchanged start
run_case changed restart
for name in foreign vendor busy-tcp busy-udp missing-cert offline bad-tls; do run_case "$name" fail; done
