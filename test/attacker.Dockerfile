# The attacker machine of the Vagrantfile, as a container.
FROM ubuntu:26.04@sha256:2431ef40ba297198424288808116592542a461063c4abe97e2bbe048582b8d49
COPY provision/attacker.sh /lab/provision/attacker.sh
RUN bash /lab/provision/attacker.sh && rm -rf /var/lib/apt/lists/*
COPY attacks /lab/attacks
CMD ["sleep", "infinity"]
