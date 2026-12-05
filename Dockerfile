FROM ghcr.io/cullenwebber/wprs:v1.0.0

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends stunnel4 postgresql-client \
    && rm -rf /var/lib/apt/lists/*
USER wprs

COPY --chmod=0755 entrypoint.sh /usr/local/bin/rock8-entrypoint.sh

ENTRYPOINT ["/usr/local/bin/rock8-entrypoint.sh"]
