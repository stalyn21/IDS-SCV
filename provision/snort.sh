#!/usr/bin/env bash
# Builds Snort 3 and its DAQ from pinned sources, verified by checksum, and installs the lab
# configuration, rules and service. It can run again: it only rebuilds if the version changed.
#   snort.sh ADDRESS    the IPv4 address of the protected host; Snort watches its interface
set -euo pipefail

SNORT_VERSION=3.13.2.0
SNORT_SHA256=298367524a31f0d4725ef12b2b06265b4e76e6545f990ae3dc3b5e4c10f6e0ea
DAQ_VERSION=3.0.29
DAQ_SHA256=136deba78d195163687eb71a6dc81b725c27fde7765b7ef70eb741c371e887a8

address=${1:?usage: snort.sh ADDRESS}
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
[[ $EUID -eq 0 ]] || { echo "error: run it as root" >&2; exit 1; }

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q --no-install-recommends \
  autoconf automake build-essential ca-certificates cmake curl ethtool flex iproute2 jq libtool \
  libdumbnet-dev libfl-dev libhwloc-dev libluajit-5.1-dev liblzma-dev libpcap-dev libpcre2-dev libssl-dev \
  libunwind-dev pkg-config uuid-dev zlib1g-dev

if [[ $(/usr/local/bin/snort -V 2>&1 || true) != *"Version $SNORT_VERSION"* ]]; then
  build=$(mktemp -d)
  trap 'rm -rf "${build:?}"' EXIT
  fetch() { # fetch FILE SHA256 URL
    curl -fsSL --retry 3 -o "$build/$1" "$3"
    echo "$2  $build/$1" | sha256sum --check --quiet
    tar -xzf "$build/$1" -C "$build"
  }
  fetch daq.tar.gz "$DAQ_SHA256" "https://github.com/snort3/libdaq/archive/refs/tags/v$DAQ_VERSION.tar.gz"
  fetch snort.tar.gz "$SNORT_SHA256" "https://github.com/snort3/snort3/archive/refs/tags/$SNORT_VERSION.tar.gz"
  (cd "$build/libdaq-$DAQ_VERSION" && ./bootstrap && ./configure --prefix=/usr/local && make -j"$(nproc)" && make install)
  ldconfig
  (cd "$build/snort3-$SNORT_VERSION" && ./configure_cmake.sh --prefix=/usr/local && make -C build -j"$(nproc)" install)
  ldconfig
fi
/usr/local/bin/snort -V

# Snort drops its privileges to this user after opening the interface.
id snort >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin snort
install -d -o snort -g snort -m 750 /var/log/snort
install -d /usr/local/etc/rules
install -m 644 "$repo/snort/local.rules" /usr/local/etc/rules/local.rules
install -m 644 "$repo/snort/lab.lua" /usr/local/etc/snort/lab.lua
install -m 755 "$repo/snort/snort-ids" /usr/local/bin/snort-ids
echo "ADDRESS=$address" > /etc/default/snort-ids

# The configuration and the rules must load before starting the service.
/usr/local/bin/snort-ids --check

if [[ -d /run/systemd/system ]]; then
  install -m 644 "$repo/snort/snort-ids.service" /etc/systemd/system/snort-ids.service
  systemctl daemon-reload
  systemctl enable snort-ids
  systemctl restart snort-ids
fi
