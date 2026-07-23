FROM debian:13-slim

LABEL maintainer="deba12" \
      description="PPTP VPN client for Docker, used to test docker-pptpd (esp. SINGLE mode)"

RUN apt-get update && \
    apt-get install -y --no-install-recommends pptp-linux ppp iproute2 && \
    rm -rf /var/lib/apt/lists/*

COPY docker-entrypoint.sh /
RUN chmod +x /docker-entrypoint.sh

ENTRYPOINT ["/docker-entrypoint.sh"]
CMD ["client_run"]
