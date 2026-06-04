#!/usr/bin/env bash
# Liveness. txAdmin mode: the panel port answers. Direct mode (TXADMIN=0): the
# game server tcp port answers. Wired to Docker HEALTHCHECK.
set -euo pipefail
case "${TXADMIN:-1}" in
	0|false|no|off)
		port="${FIVEM_PORT:-30120}"
		(exec 3<>"/dev/tcp/127.0.0.1/${port}") 2>/dev/null || exit 1
		exit 0
		;;
esac
port="${TXADMIN_PORT:-47291}"
wget -q --spider "http://127.0.0.1:${port}/" || exit 1
