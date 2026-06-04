#!/usr/bin/env bash
# Thin orchestrator: secrets -> git -> artifact -> launch. See DESIGN.md.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/log.sh
source "${here}/lib/log.sh"
# shellcheck source=lib/secrets.sh
source "${here}/lib/secrets.sh"
# shellcheck source=lib/git.sh
source "${here}/lib/git.sh"
# shellcheck source=lib/artifact.sh
source "${here}/lib/artifact.sh"
# shellcheck source=lib/launch.sh
source "${here}/lib/launch.sh"

DATA_ROOT="${DATA_ROOT:-/data}"
TX_DATA="${TX_DATA:-${DATA_ROOT}/txData}"
# txAdmin host-config requires server content to live under the txData path, so
# the server base defaults to a subfolder of it. Keeps txData + content on the
# persistent /data volume and independent of the artifact version.
SERVER_ROOT="${SERVER_ROOT:-${TX_DATA}/server}"
RESOURCES_DIR="${RESOURCES_DIR:-${SERVER_ROOT}/resources}"
CFG_DIR="${CFG_DIR:-${SERVER_ROOT}/cfg}"
SERVER_CFG="${SERVER_CFG:-${SERVER_ROOT}/server.cfg}"
FXSERVER_VERSION="${FXSERVER_VERSION:-recommended}"
GIT_REF="${GIT_REF:-main}"
ARTIFACT_CACHE="${DATA_ROOT}/artifacts"
# txAdmin v8 env config; supersedes the deprecated txDataPath/txAdminPort convars
export TXHOST_DATA_PATH="$TX_DATA"
export TXHOST_TXA_PORT="${TXADMIN_PORT:-47291}"
export TXHOST_INTERFACE="${TXADMIN_INTERFACE:-0.0.0.0}"

# Log non-secret config; secrets redacted.
_dump_env() {
	log_info "fivem-docker boot"
	log_debug "FXSERVER_VERSION=${FXSERVER_VERSION}"
	log_debug "SERVER_ROOT=${SERVER_ROOT} DATA_ROOT=${DATA_ROOT}"
	log_debug "RESOURCES_DIR=${RESOURCES_DIR} CFG_DIR=${CFG_DIR} SERVER_CFG=${SERVER_CFG}"
	log_debug "GIT_REPO=${GIT_REPO:-} GIT_RESOURCES_REPO=${GIT_RESOURCES_REPO:-} GIT_CFG_REPO=${GIT_CFG_REPO:-} GIT_REF=${GIT_REF}"
	log_debug "LICENSE_KEY=$(redact "${LICENSE_KEY:-}") GIT_TOKEN=$(redact "${GIT_TOKEN:-}")"
}

main() {
	_dump_env
	resolve_secret LICENSE_KEY
	resolve_secret GIT_TOKEN
	resolve_secret DB_PASSWORD
	require_secret LICENSE_KEY
	mkdir -p "$SERVER_ROOT" "$RESOURCES_DIR" "$CFG_DIR"
	git_provision "$SERVER_ROOT" "$RESOURCES_DIR" "$CFG_DIR" "$GIT_REF"
	mkdir -p "$ARTIFACT_CACHE"
	local resolved id url run_dir
	resolved="$(artifact_resolve "$FXSERVER_VERSION")" || exit 1
	IFS=$'\t' read -r id url <<<"$resolved"
	log_info "fxserver version resolved: ${id}"
	run_dir="$(artifact_ensure "$id" "$url" "$ARTIFACT_CACHE")" || exit 1
	artifact_prune "$ARTIFACT_CACHE" "${ARTIFACT_KEEP:-}"
	launch_server "$run_dir" "$TX_DATA" "$SERVER_CFG" "$SERVER_ROOT"
}

# Start as root only to fix ownership: the /data volume and the bind-mount parent
# dirs (resources/cfg/server.cfg) are created root-owned by docker, which blocks
# the fivem user from writing txData + cache. Chown the dirs we manage (not the
# bind-mounted children), then drop to fivem for the rest of boot + the server.
if [ "$(id -u)" -eq 0 ]; then
	mkdir -p "$DATA_ROOT" "$TX_DATA" "$SERVER_ROOT" "$ARTIFACT_CACHE"
	chown fivem:fivem "$DATA_ROOT" "$TX_DATA" "$SERVER_ROOT" "$ARTIFACT_CACHE"
	exec su-exec fivem:fivem "$0" "$@"
fi

main "$@"
