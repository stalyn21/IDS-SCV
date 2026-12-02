# IDS-SCV: un laboratorio de detección de intrusiones con Snort 3 y Vagrant

[![CI](https://github.com/stalyn21/IDS-SCV/actions/workflows/ci.yml/badge.svg)](https://github.com/stalyn21/IDS-SCV/actions/workflows/ci.yml)

**[English version](README.md)**

Dos máquinas virtuales en una red privada: `ids` ejecuta [Snort 3](https://www.snort.org/) como servicio y vigila su propia interfaz; `attacker` la escanea e intenta conectarse. Cada ataque tiene una regla que lo detecta, y el CI comprueba que cada regla se dispara, y que el tráfico normal no.

```mermaid
flowchart LR
  attacker["attacker<br/>192.168.56.20<br/>nmap, ping, nc"] -- red privada --> ids
  subgraph ids["ids · 192.168.56.10"]
    snort["Snort 3<br/>local.rules + port_scan"] --> alerts["/var/log/snort/alert_json.txt"]
    nft["nftables<br/>límite ICMP (opcional)"]
  end
```

## Requisitos

- [Vagrant](https://developer.hashicorp.com/vagrant) 2.4 o superior, con VirtualBox 7, o con libvirt y el plugin `vagrant-libvirt`
- `rsync`, para copiar el repositorio a las máquinas
- 4 GB de memoria libre y unos 10 GB de disco

## Iniciar

```bash
git clone https://github.com/stalyn21/IDS-SCV.git
cd IDS-SCV
vagrant up               # la primera vez compila Snort: unos 15 minutos
```

La máquina `ids` compila Snort 3.13.2.0 y libdaq 3.0.29 desde sus fuentes, verificadas por checksum, e inicia el servicio `snort-ids`. Volver a ejecutar `vagrant provision ids` solo recompila si cambió la versión.

## Atacar y observar

En una terminal, las alertas a medida que llegan:

```bash
vagrant ssh ids -c "sudo journalctl -u snort-ids -f"
```

En otra, los ataques: todos, o solo algunos.

```bash
vagrant ssh attacker -c "sudo /vagrant/attacks/run.sh 192.168.56.10"
vagrant ssh attacker -c "sudo /vagrant/attacks/run.sh 192.168.56.10 null-scan brute-force"
```

Cada alerta es también una línea JSON, fácil de filtrar:

```bash
vagrant ssh ids -c "sudo jq -c '{sid, msg, src_addr}' /var/log/snort/alert_json.txt"
```

## Reglas

Están en [`snort/local.rules`](snort/local.rules), con la sintaxis de Snort 3.

| SID | Detecta | Ataque |
|---|---|---|
| 1000001 | Solicitud de eco ICMP | `ping` |
| 1000002 | Solicitud de eco de más de 1000 bytes, como el ping of death | `big-ping` |
| 1000003 | Intento de conexión SSH | `ssh` |
| 1000004 | Intento de conexión FTP | `ftp` |
| 1000005 | Más de 5 conexiones SSH en 30 segundos desde la misma dirección | `brute-force` |
| 1000006 | Escaneo TCP NULL | `null-scan` |
| 116:401 | Escaneo TCP Xmas, del decodificador TCP de Snort | `xmas-scan` |
| 122:* | Escaneo de puertos, del inspector `port_scan` de Snort | `port-scan` |

Para agregar una: escríbela en `local.rules` con un SID desde 1000000, valídala con `sudo snort-ids --check` y reinicia el servicio con `sudo systemctl restart snort-ids`.

## Bloquear, no solo detectar

Snort solo detecta. Para limitar las solicitudes de eco que llegan a `ids` (una ráfaga de 7 y luego 2 por minuto):

```bash
vagrant ssh ids -c "sudo /vagrant/firewall/icmp-limit.sh 192.168.56.10"
vagrant ssh ids -c "sudo /vagrant/firewall/icmp-limit.sh --remove"
```

Usa su propia tabla de nftables, así que no toca las demás reglas de la máquina.

## Pruebas

El CI no levanta máquinas virtuales: construye ambas máquinas como contenedores con los mismos scripts de aprovisionamiento, ejecuta cada ataque y revisa las alertas. Para ejecutarlo localmente, con Docker:

```bash
bash test/run.sh
```

Comprueba que la configuración es válida y rechaza reglas rotas, que Snort corre sin root, que cada ataque dispara su regla y no las demás, que el tráfico normal no dispara nada, y que el firewall descarta el exceso sin tocar otras tablas.

## Estructura

```
├── Vagrantfile           las dos máquinas
├── provision/            instalación de cada máquina
├── snort/                reglas, configuración y servicio de Snort
├── attacks/run.sh        ataques, desde la máquina atacante
├── firewall/             límite ICMP con nftables
└── test/                 el mismo laboratorio en contenedores, para el CI
```

## Historia

Empezó en 2022 como proyecto de un curso de Administración de Sistemas y Redes, con Snort 2 sobre Ubuntu 18.04. En 2026 pasó a Snort 3 sobre Ubuntu 26.04: reglas con la sintaxis nueva y SIDs válidos, el detector de escaneos de Snort 3, nftables en lugar de vaciar iptables, Snort como servicio sin root, sin contraseñas SSH y con pruebas en CI.

## Uso responsable

Los ataques son para estas máquinas. No los ejecutes contra redes o equipos que no sean tuyos.

## Referencias

- [Documentación de Snort 3](https://docs.snort.org/)
- [Guía para escribir reglas de Snort 3](https://docs.snort.org/rules/)
- [Documentación de Vagrant](https://developer.hashicorp.com/vagrant/docs)
