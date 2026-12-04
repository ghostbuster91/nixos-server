# Bounded TCP-readiness gate, the companion to ./wait-for-dns.nix. Use it as an
# ExecStartPre after the DNS gate for services that must *connect* to a
# tailnet-only endpoint at startup.
#
# A name resolving is not the same as its address being reachable: on thunder,
# auth.<domain> resolves (via the local unbound) to thunder's own tailnet IP,
# which disappears for tens of seconds while a deploy restarts tailscaled. The
# DNS gate passes immediately, the service's connect times out, the unit lands
# in auto-restart, and switch-to-configuration reports the activation as failed
# (observed 2026-12-04 with oauth2-proxy). Waiting for the port to accept a
# connection closes that gap. Like the DNS gate, it gives up eventually so a
# genuinely-down endpoint still surfaces as a failure.
{ pkgs, lib }:
# host, port: the endpoint to wait for. Waits up to roughly tries*(2s + 3s).
host: port:
pkgs.writeShellScript "wait-for-tcp-${host}-${toString port}" ''
  set -u
  tries=60
  i=0
  while [ "$i" -lt "$tries" ]; do
    if ${pkgs.coreutils}/bin/timeout 3 ${pkgs.bash}/bin/bash -c \
      ${lib.escapeShellArg "exec 3<>/dev/tcp/${host}/${toString port}"} 2>/dev/null; then
      exit 0
    fi
    i=$((i + 1))
    sleep 2
  done
  echo "wait-for-tcp: ${host}:${toString port} not reachable after $tries attempts" >&2
  exit 1
''
