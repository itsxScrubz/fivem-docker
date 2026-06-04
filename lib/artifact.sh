#!/usr/bin/env bash
# Resolve, download, cache, and activate an fxserver (proot-linux) artifact.

ARTIFACTS_BASE="https://runtime.fivem.net/artifacts/fivem/build_proot_linux/master"
CHANGELOG_URL="https://changelogs-live.fivem.net/api/changelog/versions/linux/server"

# Extract a flat-JSON string value ("key":"value") from stdin. Avoids a jq dep
# for the four changelog fields we read.
_json_str() {
	grep -o "\"$1\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" | head -n1 | sed 's/.*:[[:space:]]*"//; s/"$//'
}

# Map a bare build number to its full NUM-HASH id by scraping the artifact
# directory listing. Needed because the download path requires the hash suffix.
_artifact_id_for_number() {
	local num="$1" listing
	listing="$(wget -qO- "${ARTIFACTS_BASE}/")" || die "artifact listing fetch failed: ${ARTIFACTS_BASE}/"
	printf '%s' "$listing" | grep -oE "${num}-[0-9a-f]{40}" | head -n1
}

# Echo "NUM-HASH<TAB>URL" for the requested version. Accepts a channel keyword
# (latest|recommended|critical|optional), a full NUM-HASH id, or a bare number.
artifact_resolve() {
	local want="$1"
	case "$want" in
		latest|recommended|critical|optional)
			local json url id
			json="$(wget -qO- "$CHANGELOG_URL")" || die "changelog fetch failed: ${CHANGELOG_URL}"
			url="$(printf '%s' "$json" | _json_str "${want}_download")"
			[[ -n "$url" ]] || die "changelog has no ${want}_download field"
			id="${url##*/master/}"; id="${id%%/*}"
			printf '%s\t%s\n' "$id" "$url"
			;;
		''|*[!0-9a-f-]*)
			die "invalid FXSERVER_VERSION: '${want}' (use a number, NUM-HASH, or channel keyword)"
			;;
		*-*)
			printf '%s\t%s/%s/fx.tar.xz\n' "$want" "$ARTIFACTS_BASE" "$want"
			;;
		*)
			local id
			id="$(_artifact_id_for_number "$want")"
			[[ -n "$id" ]] || die "build ${want} not found in artifact listing"
			printf '%s\t%s/%s/fx.tar.xz\n' "$id" "$ARTIFACTS_BASE" "$id"
			;;
	esac
}

# Ensure the artifact for $id exists under $cache_root/$id; download if missing.
# Echoes the run dir on stdout. Download is retried; extract is atomic (temp dir
# then move) so a killed pull never leaves a half-written cache entry.
artifact_ensure() {
	local id="$1" url="$2" cache_root="$3"
	local dest="${cache_root}/${id}"
	if [[ -x "${dest}/run.sh" ]]; then
		log_info "artifact ${id} present in cache"
		printf '%s\n' "$dest"
		return 0
	fi
	log_info "downloading fxserver ${id}"
	local tmp
	tmp="$(mktemp -d "${cache_root}/.dl.XXXXXX")" || die "mktemp failed under ${cache_root}"
	local tries=0
	until wget -qO "${tmp}/fx.tar.xz" "$url"; do
		tries=$((tries + 1))
		(( tries >= 3 )) && { rm -rf "$tmp"; die "download failed after ${tries} tries: ${url}"; }
		log_warn "download retry ${tries}: ${url}"
		sleep $((tries * 3))
	done
	local sz
	sz="$(stat -c '%s' "${tmp}/fx.tar.xz" 2>/dev/null || echo 0)"
	(( sz > 1000000 )) || { rm -rf "$tmp"; die "artifact too small (${sz} bytes); refusing extract"; }
	# proot-linux tarball lays out a top-level run.sh + an alpine/ rootfs; no
	# wrapper dir, so extract as-is (a strip would drop the root-level run.sh).
	tar -xJf "${tmp}/fx.tar.xz" -C "$tmp" || { rm -rf "$tmp"; die "extract failed for ${id}"; }
	rm -f "${tmp}/fx.tar.xz"
	[[ -x "${tmp}/run.sh" ]] || { rm -rf "$tmp"; die "extracted artifact missing run.sh"; }
	mv "$tmp" "$dest" || { rm -rf "$tmp"; die "publish to cache failed: ${dest}"; }
	log_info "artifact ${id} cached at ${dest}"
	printf '%s\n' "$dest"
}

# Keep only the $keep newest cached artifacts. No-op when keep is unset.
artifact_prune() {
	local cache_root="$1" keep="$2"
	[[ -z "$keep" ]] && return 0
	[[ "$keep" =~ ^[0-9]+$ ]] || { log_warn "ARTIFACT_KEEP not a number: ${keep}"; return 0; }
	local dirs i=0 d
	mapfile -t dirs < <(ls -1dt "${cache_root}"/*/ 2>/dev/null)
	for d in "${dirs[@]}"; do
		i=$((i + 1))
		(( i <= keep )) && continue
		log_info "pruning old artifact ${d}"
		rm -rf "$d"
	done
}

# Point $link at the active artifact dir.
artifact_activate() {
	ln -sfn "$1" "$2"
}
