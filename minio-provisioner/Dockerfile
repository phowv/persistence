FROM docker.io/pgsty/silo:latest

WORKDIR /provisioner

COPY start.sh .
COPY policies/ ./policies/

RUN chmod +x start.sh

ENTRYPOINT ["/bin/sh", "/provisioner/start.sh"]
