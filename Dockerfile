# Generic FiveM (cfx) server runtime. fxserver artifact + content selected at
# run time; nothing game-specific is baked in.
FROM alpine:3.21

# fxserver bundles its own musl loader + libs, but a server child spawned without
# that library-path needs the C++ runtime present system-wide; libstdc++/libgcc
# cover the relocation symbols it links against. su-exec drops root -> fivem after
# the entrypoint fixes volume/bind-mount ownership. tini = init for signals/reaping.
RUN apk add --no-cache bash git ca-certificates tini xz tar wget libstdc++ libgcc su-exec \
	&& addgroup -g 30120 fivem \
	&& adduser -u 30120 -G fivem -D -h /data fivem

COPY entrypoint.sh healthcheck.sh /opt/fivem-docker/
COPY lib/ /opt/fivem-docker/lib/
RUN chmod +x /opt/fivem-docker/entrypoint.sh /opt/fivem-docker/healthcheck.sh /opt/fivem-docker/lib/*.sh \
	&& mkdir -p /data \
	&& chown -R fivem:fivem /data /opt/fivem-docker

# No USER directive: the entrypoint starts as root to chown the /data volume and
# the root-owned bind-mount parent dirs, then re-execs itself as fivem via su-exec.
WORKDIR /data

ENV DATA_ROOT=/data \
	FXSERVER_VERSION=recommended \
	TXADMIN_PORT=47291 \
	FIVEM_PORT=30120

EXPOSE 30120/tcp 30120/udp 47291/tcp
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=120s --retries=3 \
	CMD /opt/fivem-docker/healthcheck.sh

ENTRYPOINT ["/sbin/tini", "--", "/opt/fivem-docker/entrypoint.sh"]
