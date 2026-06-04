#!/usr/bin/env bash
# Leveled logging + secret redaction. Sourced by every other lib.

LOG_LEVEL="${LOG_LEVEL:-info}"

# Color only on a tty (or forced); container logs stay plain otherwise.
if [[ -t 2 || -n "${FORCE_COLOR:-}" ]]; then
	_c_red=$'\033[31m'; _c_yel=$'\033[33m'; _c_blu=$'\033[34m'; _c_gry=$'\033[90m'; _c_rst=$'\033[0m'
else
	_c_red=; _c_yel=; _c_blu=; _c_gry=; _c_rst=
fi

_log_rank() {
	case "$1" in
		debug) echo 0 ;;
		info) echo 1 ;;
		warn) echo 2 ;;
		error) echo 3 ;;
		*) echo 1 ;;
	esac
}

_log() {
	local level="$1"; shift
	local want have
	want="$(_log_rank "$LOG_LEVEL")"
	have="$(_log_rank "$level")"
	(( have < want )) && return 0
	local ts color=
	ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
	case "$level" in
		error) color=$_c_red ;;
		warn) color=$_c_yel ;;
		debug) color=$_c_gry ;;
		*) color=$_c_blu ;;
	esac
	printf '%s%s [%s]%s %s\n' "$color" "$ts" "${level^^}" "$_c_rst" "$*" >&2
}

log_debug() { _log debug "$@"; }
log_info()  { _log info  "$@"; }
log_warn()  { _log warn  "$@"; }
log_error() { _log error "$@"; }

# Log error then exit non-zero. Boot guards call this to fail fast.
die() {
	log_error "$@"
	exit 1
}

# Mask a secret for env dumps. Keeps first 3 chars so a value is identifiable
# without disclosing it.
redact() {
	local v="$1"
	[[ -z "$v" ]] && { printf '<empty>'; return; }
	(( ${#v} <= 3 )) && { printf '***'; return; }
	printf '%s***' "${v:0:3}"
}
