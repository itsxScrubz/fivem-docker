#!/usr/bin/env bash
# Resolve VAR / VAR_FILE pairs into the environment, validate required ones.

# Populate $name from ${name}_FILE when that file var is set. The file wins over
# an inline value; both-set is a warning, not an error.
# Security: file value is never logged; optional strict perms check rejects a
# group/world-readable secret file.
resolve_secret() {
	local name="$1"
	local file_var="${name}_FILE"
	local file_path="${!file_var:-}"
	[[ -z "$file_path" ]] && return 0
	[[ -r "$file_path" ]] || die "secret file for ${name} not readable: ${file_path}"
	if [[ -n "${SECRETS_STRICT_PERMS:-}" ]]; then
		local mode
		mode="$(stat -c '%a' "$file_path" 2>/dev/null || echo '')"
		[[ "$mode" =~ [0-7][0-7][4-7]$ ]] && die "secret file ${file_path} is group/world readable (mode ${mode})"
	fi
	[[ -n "${!name:-}" ]] && log_warn "${name} and ${file_var} both set; ${file_var} wins"
	export "${name}"="$(< "$file_path")"
}

# Abort if a required var is still empty after resolution.
require_secret() {
	local name="$1"
	[[ -n "${!name:-}" ]] || die "required secret ${name} (or ${name}_FILE) is unset"
}
