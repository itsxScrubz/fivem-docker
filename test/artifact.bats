#!/usr/bin/env bats
load helper

setup() {
	source_libs
}

@test "artifact_resolve builds url for a full NUM-HASH id" {
	id="25770-8ddccd4e4df00000000000000000000000000000"
	run artifact_resolve "$id"
	[ "$status" -eq 0 ]
	[[ "$output" == *"build_proot_linux/master/${id}/fx.tar.xz"* ]]
}

@test "artifact_resolve emits id<TAB>url for NUM-HASH" {
	id="25770-8ddccd4e4df00000000000000000000000000000"
	run artifact_resolve "$id"
	[[ "$output" == "${id}"$'\t'* ]]
}

@test "artifact_resolve rejects junk input" {
	run artifact_resolve "not a version"
	[ "$status" -ne 0 ]
}

@test "artifact_resolve rejects empty input" {
	run artifact_resolve ""
	[ "$status" -ne 0 ]
}

@test "artifact_resolve resolves a channel via mocked changelog" {
	wget() {
		cat <<-'JSON'
		{"recommended":"25770","recommended_download":"https://runtime.fivem.net/artifacts/fivem/build_proot_linux/master/25770-abc/fx.tar.xz"}
		JSON
	}
	export -f wget
	run artifact_resolve recommended
	[ "$status" -eq 0 ]
	[[ "$output" == "25770-abc"$'\t'*"25770-abc/fx.tar.xz" ]]
}

@test "artifact_prune is a no-op when keep unset" {
	run artifact_prune "/tmp" ""
	[ "$status" -eq 0 ]
}
