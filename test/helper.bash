# Shared bats setup: source the libs under test.
source_libs() {
	local dir="${BATS_TEST_DIRNAME}/.."
	source "${dir}/lib/log.sh"
	source "${dir}/lib/secrets.sh"
	source "${dir}/lib/artifact.sh"
	source "${dir}/lib/git.sh"
}
