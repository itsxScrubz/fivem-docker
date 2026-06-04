#!/usr/bin/env bats
load helper

setup() {
	source_libs
}

@test "resolve_secret pulls value from _FILE" {
	tmp="$(mktemp)"
	printf 'sekret' > "$tmp"
	FOO_FILE="$tmp" resolve_secret FOO
	[ "$FOO" = "sekret" ]
	rm -f "$tmp"
}

@test "resolve_secret is a no-op when no _FILE set" {
	unset BAR BAR_FILE || true
	resolve_secret BAR
	[ -z "${BAR:-}" ]
}

@test "resolve_secret aborts on unreadable _FILE" {
	run resolve_secret MISSING <<<""
	MISSING_FILE="/no/such/file" run resolve_secret MISSING
	[ "$status" -ne 0 ]
}

@test "require_secret aborts when empty" {
	unset NEEDED || true
	run require_secret NEEDED
	[ "$status" -ne 0 ]
}

@test "require_secret passes when set" {
	NEEDED="x" run require_secret NEEDED
	[ "$status" -eq 0 ]
}
