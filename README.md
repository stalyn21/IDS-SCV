# IDS-SCV: an intrusion detection lab with Snort 3 and Vagrant

[![CI](https://github.com/stalyn21/IDS-SCV/actions/workflows/ci.yml/badge.svg)](https://github.com/stalyn21/IDS-SCV/actions/workflows/ci.yml)

**[Versión en español](README.es.md)**

Two virtual machines on a private network: `ids` runs [Snort 3](https://www.snort.org/) as a service and watches its own interface; `attacker` scans it and tries to connect. Each attack has a rule that detects it, and CI checks that every rule fires, and that normal traffic does not.

```mermaid
flowchart LR
  attacker["attacker<br/>192.168.56.20<br/>nmap, ping, nc"] -- private network --> ids
  subgraph ids["ids · 192.168.56.10"]
    snort["Snort 3<br/>local.rules + port_scan"] --> alerts["/var/log/snort/alert_json.txt"]
    nft["nftables<br/>ICMP limit (optional)"]
  end
```

## Requirements

- [Vagrant](https://developer.hashicorp.com/vagrant) 2.4 or later, with VirtualBox 7, or with libvirt and the `vagrant-libvirt` plugin
- `rsync`, to copy the repository into the machines
- 4 GB of free memory and about 10 GB of disk

## Start

```bash
git clone https://github.com/stalyn21/IDS-SCV.git
cd IDS-SCV
vagrant up               # the first time it compiles Snort: about 15 minutes
```

The `ids` machine compiles Snort 3.13.2.0 and libdaq 3.0.29 from their sources, verified by checksum, and starts the `snort-ids` service. Running `vagrant provision ids` again only rebuilds if the version changed.

## Attack and watch

In one terminal, the alerts as they arrive:

```bash
vagrant ssh ids -c "sudo journalctl -u snort-ids -f"
```

In another one, the attacks: all of them, or only some.

```bash
vagrant ssh attacker -c "sudo /vagrant/attacks/run.sh 192.168.56.10"
vagrant ssh attacker -c "sudo /vagrant/attacks/run.sh 192.168.56.10 null-scan brute-force"
```

Each alert is also a JSON line, easy to filter:

```bash
vagrant ssh ids -c "sudo jq -c '{sid, msg, src_addr}' /var/log/snort/alert_json.txt"
```

## Rules

They are in [`snort/local.rules`](snort/local.rules), in Snort 3 syntax.

| SID | Detects | Attack |
|---|---|---|
| 1000001 | ICMP echo request | `ping` |
| 1000002 | Echo request larger than 1000 bytes, like the ping of death | `big-ping` |
| 1000003 | SSH connection attempt | `ssh` |
| 1000004 | FTP connection attempt | `ftp` |
| 1000005 | More than 5 SSH connections in 30 seconds from the same address | `brute-force` |
| 1000006 | TCP NULL scan | `null-scan` |
| 116:401 | TCP Xmas scan, from the TCP decoder of Snort | `xmas-scan` |
| 122:* | Port scan, from the `port_scan` inspector of Snort | `port-scan` |

To add one: write it in `local.rules` with a SID from 1000000 up, validate it with `sudo snort-ids --check` and restart the service with `sudo systemctl restart snort-ids`.

## Block, not only detect

Snort only detects. To limit the echo requests that reach `ids` (a burst of 7, then 2 per minute):

```bash
vagrant ssh ids -c "sudo /vagrant/firewall/icmp-limit.sh 192.168.56.10"
vagrant ssh ids -c "sudo /vagrant/firewall/icmp-limit.sh --remove"
```

It uses its own nftables table, so it does not touch the other rules of the machine.

## Tests

CI does not start virtual machines: it builds both machines as containers with the same provisioning scripts, runs each attack and checks the alerts. To run it locally, with Docker:

```bash
bash test/run.sh
```

It checks that the configuration is valid and rejects broken rules, that Snort runs without root, that each attack raises its rule and not the others, that normal traffic raises nothing, and that the firewall drops the excess and leaves other tables alone.

## Structure

```
├── Vagrantfile           the two machines
├── provision/            installation of each machine
├── snort/                rules, configuration and service of Snort
├── attacks/run.sh        attacks, from the attacker machine
├── firewall/             ICMP limit with nftables
└── test/                 the same lab in containers, for CI
```

## History

It started in 2022 as a project for a System and Network Administration course, with Snort 2 on Ubuntu 18.04. In 2026 it moved to Snort 3 on Ubuntu 26.04: rules in the new syntax and with valid SIDs, the scanner of Snort 3, nftables instead of flushing iptables, Snort as a service without root, no SSH passwords, and tests in CI.

## Responsible use

The attacks are for these machines. Do not run them against networks or hosts that are not yours.

## References

- [Snort 3 documentation](https://docs.snort.org/)
- [Snort 3 rule writing guide](https://docs.snort.org/rules/)
- [Vagrant documentation](https://developer.hashicorp.com/vagrant/docs)
