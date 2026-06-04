#!/usr/bin/env bats
load helper

setup() {
	source_libs
	CALLS="$(mktemp)"
	# stub: record "repo|ref|dir" per git_sync call; mirror the real empty-repo
	# early return so bind mode records nothing
	git_sync() { [[ -z "$1" ]] && return 0; printf '%s|%s|%s\n' "$1" "$2" "$3" >> "$CALLS"; }
	export CALLS
}

teardown() {
	rm -f "$CALLS"
}

@test "git_provision rejects monorepo + split set together" {
	GIT_REPO="mono" GIT_RESOURCES_REPO="res" run git_provision /server /server/resources /server/cfg main
	[ "$status" -ne 0 ]
}

@test "git_provision monorepo syncs the server root" {
	GIT_REPO="mono" git_provision /server /server/resources /server/cfg main
	grep -q '^mono|main|/server$' "$CALLS"
}

@test "git_provision split syncs resources and cfg dirs" {
	GIT_RESOURCES_REPO="res" GIT_CFG_REPO="cfg" git_provision /server /server/resources /server/cfg dev
	grep -q '^res|dev|/server/resources$' "$CALLS"
	grep -q '^cfg|dev|/server/cfg$' "$CALLS"
}

@test "git_provision bind mode syncs nothing" {
	git_provision /server /server/resources /server/cfg main
	# git_sync stub records nothing because both repo args are empty
	[ ! -s "$CALLS" ]
}

@test "git_sync skips fetch/reset on existing repo when GIT_AUTOPULL off" {
	# drop the setup() stub so the real git_sync runs
	source_libs
	d="$(mktemp -d)"
	mkdir "$d/.git"
	# fail loudly if git is actually invoked
	git() { echo "git invoked: $*" >&2; return 1; }
	GIT_AUTOPULL=0 run git_sync "repo" "main" "$d"
	rm -rf "$d"
	[ "$status" -eq 0 ]
	[[ "$output" == *"leaving"* ]]
}
