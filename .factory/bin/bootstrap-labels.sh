#!/usr/bin/env bash
# Create or update every label in labels.tsv using the gh CLI (idempotent).
source "$(dirname "$0")/lib.sh"
while IFS=$'\t' read -r name color desc; do
  { [ -z "${name:-}" ] || [[ "$name" == \#* ]]; } && continue
  run gh label create "$name" --color "$color" --description "$desc" --force
done < "$FACTORY_DIR/labels.tsv"
log "labels ready"
