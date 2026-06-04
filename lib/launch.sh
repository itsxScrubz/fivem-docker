#!/usr/bin/env bash
# Launch the server. Two modes:
#   txAdmin (default) — run.sh boots the txAdmin panel; you point it at the cfg.
#   direct (TXADMIN=0) — fxserver execs SERVER_CFG itself, no panel.
# Never returns on success (exec).

launch_server() {
	local run_dir="$1" tx_data="$2" server_cfg="$3" server_root="$4"
	[[ -x "${run_dir}/run.sh" ]] || die "run.sh not found in ${run_dir}"
	# cfx convar read by the server
	local lic=()
	[[ -n "${LICENSE_KEY:-}" ]] && lic=( "+set" "sv_licenseKey" "$LICENSE_KEY" )
	case "${TXADMIN:-1}" in
		0|false|no|off)
			# direct mode: cwd = server base so relative `exec`/resource paths in
			# server.cfg resolve; fxserver runs the cfg, no txAdmin.
			[[ -f "$server_cfg" ]] || die "SERVER_CFG not found: ${server_cfg} (direct mode needs it)"
			log_info "launching fxserver directly (no txAdmin); cfg=${server_cfg}"
			cd "$server_root" || die "cannot cd ${server_root}"
			exec "${run_dir}/run.sh" +exec "$server_cfg" "${lic[@]}"
			;;
	esac
	# txAdmin mode: txData + port + interface come from TXHOST_* env (entrypoint).
	mkdir -p "$tx_data"
	log_info "starting txAdmin on :${TXADMIN_PORT:-47291} (txData=${tx_data})"
	log_info "first run: open the panel, register, set base folder ${server_root} and cfg ${server_cfg}"
	cd "$run_dir" || die "cannot cd ${run_dir}"
	exec ./run.sh "${lic[@]}"
}
