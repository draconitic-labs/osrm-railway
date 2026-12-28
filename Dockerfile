FROM docker.io/library/caddy:2-alpine AS caddy

FROM ghcr.io/project-osrm/osrm-backend:v26.11.0-debian
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*
COPY --from=caddy /usr/bin/caddy /usr/bin/caddy
COPY Caddyfile start.sh /app/
COPY www /srv
ENV PORT=8080
CMD ["/app/start.sh"]
