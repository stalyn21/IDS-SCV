#!/usr/bin/env bash
# The tools of the attacker machine.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "error: run it as root" >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q --no-install-recommends iputils-ping netcat-openbsd nmap
