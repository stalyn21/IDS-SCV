#!/usr/bin/env bash
# Attacks against the lab, from the attacker machine. Each one triggers a rule of snort/local.rules.
#   run.sh TARGET [ATTACK...]   without attacks, runs all of them
# Use it only against hosts that are yours: scanning other networks can be illegal.
set -euo pipefail

target=${1:?usage: run.sh TARGET [ATTACK...]}
shift
all=(ping big-ping ssh brute-force ftp null-scan xmas-scan port-scan)
(($# > 0)) || set -- "${all[@]}"
[[ $EUID -eq 0 ]] || { echo "error: run it with sudo: the scans need raw sockets" >&2; exit 1; }

knock() { nc -z -w 1 "$target" "$1" || true; }  # a closed port is fine: the SYN is what counts

for attack; do
  echo "== $attack"
  case $attack in
    ping) ping -c 3 -i 0.3 "$target" ;;
    big-ping) ping -c 3 -i 0.3 -s 1400 "$target" ;;
    ssh) knock 22 ;;
    brute-force) for _ in 1 2 3 4 5 6 7 8; do knock 22; done ;;
    ftp) knock 21 ;;
    null-scan) nmap -sN -Pn -n -p 1-100 "$target" ;;
    xmas-scan) nmap -sX -Pn -n -p 1-100 "$target" ;;
    port-scan) nmap -sS -Pn -n -p 1-1000 -T4 "$target" ;;
    *) echo "error: unknown attack $attack. Known: ${all[*]}" >&2; exit 1 ;;
  esac
done
