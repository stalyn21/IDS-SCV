# The IDS machine of the Vagrantfile, as a container: the same provisioning, for the tests.
FROM ubuntu:26.04@sha256:2431ef40ba297198424288808116592542a461063c4abe97e2bbe048582b8d49
COPY provision /lab/provision
COPY snort /lab/snort
COPY firewall /lab/firewall
# hadolint ignore=DL3008
RUN apt-get update -q && apt-get install -y -q --no-install-recommends nftables \
  && bash /lab/provision/snort.sh 10.56.0.10 \
  && rm -rf /var/lib/apt/lists/*
CMD ["/usr/local/bin/snort-ids"]
