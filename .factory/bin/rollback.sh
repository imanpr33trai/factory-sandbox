#!/usr/bin/env bash
# Platform-specific rollback hook, disabled by default.
#   FACTORY_ALLOW_ROLLBACK=true  FACTORY_ROLLBACK_CMD='vercel rollback'   (verify flags for your platform)
source "$(dirname "$0")/lib.sh"
[ "${FACTORY_ALLOW_ROLLBACK:-false}" = true ] || { log "rollback disabled (set FACTORY_ALLOW_ROLLBACK=true)"; exit 1; }
[ -n "${FACTORY_ROLLBACK_CMD:-}" ] || { log "set FACTORY_ROLLBACK_CMD"; exit 1; }
log "rolling back: $FACTORY_ROLLBACK_CMD"
run bash -c "$FACTORY_ROLLBACK_CMD"
