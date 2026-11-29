#!/bin/bash
# ============================================================
# gate.sh - the only door for n8n's SSH key on the hosting server (<SRV_HOST>)
# Used as a forced command in /root/.ssh/authorized_keys:
#   command="/root/mentenanta/gate.sh",no-port-forwarding,no-X11-forwarding,no-agent-forwarding,no-pty,from="<N8N_IPV4>,<N8N_IPV6>" ssh-ed25519 AAAA... n8n-maintenance
# Whatever n8n sends, sshd runs this script instead and puts the requested
# command in $SSH_ORIGINAL_COMMAND. Anything outside the allowlist below is
# refused and logged. Arguments are validated by strict regex before use.
# ============================================================
set -u
LOG=/root/mentenanta/gate.log
PY=/usr/bin/python3
M=/root/mentenanta/mentenanta_srv.py
CMD="${SSH_ORIGINAL_COMMAND:-}"

echo "$(date '+%F %T') ${SSH_CLIENT:-local} :: $CMD" >> "$LOG"

# n8n's SSH node sends "cd <cwd> ; <command>" (observed in gate.log).
# Accept only that prefix, with a plain path, then validate the rest.
if [[ "$CMD" =~ ^cd\ /[A-Za-z0-9/_.-]*\ (\;|\&\&)\ (.+)$ ]]; then
  CMD="${BASH_REMATCH[2]}"
fi

ID='[0-9]{8}-[0-9]{4}'                 # plan id: YYYYMMDD-HHMM
DOM='[a-z0-9][a-z0-9.-]{1,252}'        # domain
SLUG='[a-z0-9][a-z0-9._-]{0,99}'       # plugin slug
VER='[0-9][0-9A-Za-z.-]{0,30}'         # version

if   [[ "$CMD" =~ ^plan$ ]] \
  || [[ "$CMD" =~ ^preflight$ ]] \
  || [[ "$CMD" =~ ^postcheck$ ]] \
  || [[ "$CMD" =~ ^diag$ ]] \
  || [[ "$CMD" =~ ^(run|status|log|postcheck)\ $ID$ ]] \
  || [[ "$CMD" =~ ^diag\ $DOM$ ]] \
  || [[ "$CMD" =~ ^rollback-plugin\ $DOM\ $SLUG\ $VER$ ]]; then
  # shellcheck disable=SC2086  # arguments already validated by the regexes above
  exec "$PY" "$M" $CMD
fi

echo "$(date '+%F %T') REFUSED: $CMD" >> "$LOG"
echo '{"ok": false, "eroare": "comanda nepermisa"}'
exit 1
