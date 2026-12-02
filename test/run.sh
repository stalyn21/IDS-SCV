#!/usr/bin/env bash
# Starts the lab in containers, runs each attack and checks the alerts that Snort writes.
#   test/run.sh           build, test and remove everything
#   KEEP=1 test/run.sh    leave the containers running, to look at them
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

compose() { docker compose -f compose.yml "$@"; }
ids() { compose exec -T ids "$@"; }
attacker() { compose exec -T attacker "$@"; }
TARGET=10.56.0.10
passed=0 failed=0

ok() { echo "  ok    $1"; passed=$((passed + 1)); }
fail() { echo "  FAIL  $1"; [[ -z ${2:-} ]] || echo "        $2"; failed=$((failed + 1)); }

finish() {
  [[ ${KEEP:-} ]] || compose down --volumes --remove-orphans >/dev/null 2>&1 || true
}
trap finish EXIT

# count GID SID: alerts of that rule so far.
count() {
  ids bash -c "test -f /var/log/snort/alert_json.txt && jq -s 'map(select(.gid == $1 and .sid == $2)) | length' /var/log/snort/alert_json.txt || echo 0"
}

# detects NAME ATTACK GID:SID [QUIET_GID:SID...]: the attack raises the first rule, and not the others.
detects() {
  local name=$1 attack=$2 rule=$3 before after
  shift 3
  local -A quiet=()
  for other; do quiet[$other]=$(count "${other%:*}" "${other#*:}"); done
  before=$(count "${rule%:*}" "${rule#*:}")
  attacker /lab/attacks/run.sh "$TARGET" "$attack" >/dev/null 2>&1 || true
  for _ in $(seq 20); do
    after=$(count "${rule%:*}" "${rule#*:}")
    ((after > before)) && break
    sleep 0.5
  done
  if ((after <= before)); then
    fail "$name" "no alert $rule after the attack $attack"
    return
  fi
  for other in "${!quiet[@]}"; do
    if (($(count "${other%:*}" "${other#*:}") != quiet[$other])); then
      fail "$name" "the attack $attack also raised $other"
      return
    fi
  done
  ok "$name"
}

echo "== build and start"
compose up -d --build --quiet-pull
for _ in $(seq 60); do
  compose logs ids 2>/dev/null | grep -q "Commencing packet processing" && break
  sleep 1
done
compose logs ids | grep -q "Commencing packet processing" || { compose logs ids; exit 1; }

echo "== configuration"
if ids snort-ids --check >/dev/null 2>&1; then ok "the configuration and the rules are valid"; else fail "the configuration is not valid"; fi
if ids bash -c 'SNORT_HOME_NET=10.56.0.10/32 snort -c /usr/local/etc/snort/snort.lua --tweaks lab -T -q \
    --rule "alert tcp any any -> any any ( msg:\"x\"; flagz:S; sid:1999999; )"' >/dev/null 2>&1; then
  fail "a broken rule is rejected"
else
  ok "a broken rule is rejected"
fi
if [[ $(ids grep -m 1 '^Uid:' /proc/1/status | cut -f 2) == $(ids id -u snort) ]]; then ok "Snort runs as the snort user"; else fail "Snort does not run as the snort user"; fi

echo "== normal traffic"
attacker bash -c "nc -z -w 1 $TARGET 8080 || true"
attacker ping -c 1 -W 1 10.56.0.1 >/dev/null 2>&1 || true
sleep 1
if [[ $(ids bash -c "test -f /var/log/snort/alert_json.txt && jq -s 'map(select(.sid >= 1000000 or .gid == 122)) | length' /var/log/snort/alert_json.txt || echo 0") == 0 ]]; then
  ok "a connection to another port raises nothing"
else
  fail "a connection to another port raises alerts"
fi

echo "== attacks"
detects "ping" ping 1:1000001 1:1000002
detects "ping of death" big-ping 1:1000002
detects "one SSH connection" ssh 1:1000003 1:1000005
detects "SSH brute force" brute-force 1:1000005
detects "FTP" ftp 1:1000004 1:1000003
detects "NULL scan" null-scan 1:1000006 116:401
detects "Xmas scan, by the decoder of Snort" xmas-scan 116:401 1:1000006
detects "port scan" port-scan 122:1

echo "== firewall"
ids nft add table inet other
ids /lab/firewall/icmp-limit.sh "$TARGET" >/dev/null
received=$(attacker ping -c 15 -i 0.2 -W 1 "$TARGET" 2>/dev/null | awk '/received/ {print $4}' || true)
if ((${received:-0} >= 7 && ${received:-0} <= 8)); then
  ok "the firewall lets 7 echo requests pass, and drops the rest ($received of 15)"
else
  fail "the firewall limit" "$received of 15 echo requests were answered; expected 7 or 8"
fi
if ids nft list table inet other >/dev/null 2>&1; then ok "the firewall keeps the other tables"; else fail "the firewall deleted other tables"; fi
ids /lab/firewall/icmp-limit.sh --remove
received=$(attacker ping -c 5 -i 0.2 -W 1 "$TARGET" 2>/dev/null | awk '/received/ {print $4}' || true)
if [[ $received == 5 ]]; then ok "removing the firewall restores the pings"; else fail "removing the firewall" "$received of 5"; fi

echo
echo "$passed passed, $failed failed"
((failed == 0))
