# Pinned, so a rebuild cannot change the nginx version by itself.
FROM nginx:1.31.7

RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*

COPY nginx.conf /etc/nginx/nginx.conf
COPY conf.d/ /etc/nginx/conf.d/
COPY includes/ /etc/nginx/includes/

# Cache dir
RUN mkdir -p /nginx-cache

# No logrotate here: the image sends access.log and error.log to stdout and stderr, and Docker
# rotates them. logrotate/nginx is for a server that runs nginx without Docker.

HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
    CMD curl -fsS -o /dev/null http://127.0.0.1/nginx-health || exit 1

# Run it with a read-only disk and only the rights nginx needs:
#   read_only: true
#   tmpfs: [/run, /var/cache/nginx, /nginx-cache]
#   security_opt: ["no-new-privileges:true"]
#   cap_drop: [ALL]
#   cap_add: [NET_BIND_SERVICE, SETUID, SETGID, CHOWN]
# For a cache that survives a restart, mount a volume on /nginx-cache instead of the tmpfs.
EXPOSE 80 443
