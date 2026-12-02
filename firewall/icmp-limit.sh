#!/usr/bin/env bash
# Limits the echo requests that reach ADDRESS: a burst of 7, then 2 per minute. Snort detects; this blocks.
#   icmp-limit.sh ADDRESS     apply (again, if it changed)
#   icmp-limit.sh --remove    remove it
# It uses its own nftables table, so it never touches the other rules of the host.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "error: run it as root" >&2; exit 1; }

nft delete table inet ids_lab 2>/dev/null || true
[[ ${1:?usage: icmp-limit.sh ADDRESS | --remove} == --remove ]] && exit 0

nft -f - <<EOF
table inet ids_lab {
  chain input {
    type filter hook input priority filter; policy accept;
    ip daddr $1 icmp type echo-request limit rate over 2/minute burst 7 packets counter drop
  }
}
EOF
nft list table inet ids_lab
