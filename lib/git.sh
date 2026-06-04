#!/usr/bin/env bash
# Boot-time git provisioning. A managed dir is git-owned XOR bind-mounted.

# Write a throwaway askpass helper feeding GIT_TOKEN to git over https.
# Security: the token is never baked into the stored remote URL (which would
# persist it in .git/config); it lives only in this 0700 temp script.
_git_askpass_setup() {
	[[ -z "${GIT_TOKEN:-}" ]] && return 0
	local f
	f="$(mktemp)"
	# $1 is literal in the generated askpass script, not expanded here
	# shellcheck disable=SC2016
	printf '#!/bin/sh\ncase "$1" in *[Uu]sername*) echo "%s";; *) echo "%s";; esac\n' \
		"${GIT_USERNAME:-x-access-token}" "$GIT_TOKEN" > "$f"
	chmod 700 "$f"
	export GIT_ASKPASS="$f"
	printf '%s' "$f"
}

_git_askpass_teardown() {
	local f="$1"
	[[ -n "$f" && -f "$f" ]] && rm -f "$f"
	unset GIT_ASKPASS
}

# Clone (fresh) or update (existing) $repo@$ref into $dir. No-op for empty repo.
# Update path is fetch + hard reset: boot-only model means no local edits to
# preserve, so a clean reset avoids merge conflicts on restart.
git_sync() {
	local repo="$1" ref="$2" dir="$3"
	[[ -z "$repo" ]] && return 0
	local askpass
	askpass="$(_git_askpass_setup)"
	if [[ -d "${dir}/.git" ]]; then
		# autopull off: leave an existing checkout untouched so a dev's local
		# branch/work survives restarts. A fetch+reset would hard-discard it.
		case "${GIT_AUTOPULL:-1}" in
			0|false|no|off)
				log_info "GIT_AUTOPULL disabled; leaving ${dir} as-is"
				_git_askpass_teardown "$askpass"
				return 0
				;;
		esac
		log_info "git fetch ${repo}@${ref} -> ${dir}"
		git -C "$dir" fetch --depth 1 origin "$ref" || { _git_askpass_teardown "$askpass"; die "git fetch failed: ${repo}"; }
		git -C "$dir" reset --hard FETCH_HEAD || { _git_askpass_teardown "$askpass"; die "git reset failed: ${dir}"; }
	else
		# refuse to clone onto a populated non-repo dir: that means a bind mount
		# is present, and bind XOR git forbids the container also git-managing it
		if [[ -d "$dir" && -n "$(ls -A "$dir" 2>/dev/null)" ]]; then
			_git_askpass_teardown "$askpass"
			die "git-managed dir ${dir} is non-empty and not a repo; bind-mount XOR git, pick one"
		fi
		log_info "git clone ${repo}@${ref} -> ${dir}"
		git clone --depth 1 --branch "$ref" "$repo" "$dir" 2>/dev/null \
			|| git clone --depth 1 "$repo" "$dir" \
			|| { _git_askpass_teardown "$askpass"; die "git clone failed: ${repo}"; }
		git -C "$dir" rev-parse --verify HEAD >/dev/null 2>&1 \
			|| { _git_askpass_teardown "$askpass"; die "git checkout failed: ${ref}"; }
	fi
	_git_askpass_teardown "$askpass"
}

# Pick monorepo vs split mode from env and provision. Enforces one mode only.
git_provision() {
	local server_root="$1" resources_dir="$2" cfg_dir="$3" ref="$4"
	if [[ -n "${GIT_REPO:-}" ]]; then
		[[ -n "${GIT_RESOURCES_REPO:-}${GIT_CFG_REPO:-}" ]] \
			&& die "GIT_REPO (monorepo) set alongside split repos; pick one mode"
		git_sync "$GIT_REPO" "$ref" "$server_root"
		return 0
	fi
	git_sync "${GIT_RESOURCES_REPO:-}" "$ref" "$resources_dir"
	git_sync "${GIT_CFG_REPO:-}" "$ref" "$cfg_dir"
}
