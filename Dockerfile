FROM ghcr.io/cullenwebber/wprs:v1.0.0

COPY --chmod=0755 entrypoint.sh /usr/local/bin/rock8-entrypoint.sh

ENTRYPOINT ["/usr/local/bin/rock8-entrypoint.sh"]
