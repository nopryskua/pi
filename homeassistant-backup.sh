#!/usr/bin/env bash
set -Eeuo pipefail

COMPOSE_DIR="${HOMEASSISTANT_COMPOSE_DIR:-/opt/homeassistant}"
REMOTE="b2:nestor-backup-random/home-assist"
RCLONE="${RCLONE_BIN:-/usr/bin/rclone}"

log() {
  printf '%s %s\n' "$(date --iso-8601=seconds)" "$*"
}

if [[ ! -x "$RCLONE" ]]; then
  log "FAILED: rclone executable not found: $RCLONE" >&2
  exit 1
fi
if [[ ! -f "$COMPOSE_DIR/compose.yaml" ]]; then
  log "FAILED: Compose file not found: $COMPOSE_DIR/compose.yaml" >&2
  exit 1
fi

timestamp="$(date -u +%Y%m%dT%H%M%SZ)"
archive="$(mktemp "${TMPDIR:-/tmp}/homeassistant-${timestamp}-XXXXXX.tar.gz")"
running_services=()
services_may_be_stopped=0

log "START: Home Assistant backup"

cleanup() {
  result=$?
  if (( services_may_be_stopped )) && (( ${#running_services[@]} )); then
    if ! docker compose --project-directory "$COMPOSE_DIR" start "${running_services[@]}"; then
      echo "Could not restart Home Assistant services; start them manually." >&2
      result=1
    fi
  fi
  rm -f "$archive"
  if (( result != 0 )); then
    log "FAILED: backup exited with status $result" >&2
  fi
  exit "$result"
}
trap cleanup EXIT

services_output="$(docker compose --project-directory "$COMPOSE_DIR" ps --services --status running)"
if [[ -n "$services_output" ]]; then
  mapfile -t running_services <<< "$services_output"
fi

if (( ${#running_services[@]} )); then
  services_may_be_stopped=1
  docker compose --project-directory "$COMPOSE_DIR" stop "${running_services[@]}"
fi

# Use the Home Assistant image's root tar to read protected .storage files,
# while mounting the deployment read-only and keeping the archive on the host.
docker run --rm --user 0:0 --network none \
  --volume "$COMPOSE_DIR:/source:ro" \
  --entrypoint /bin/tar ghcr.io/home-assistant/home-assistant:stable \
  -C /source -czf - . > "$archive"

if (( services_may_be_stopped )); then
  docker compose --project-directory "$COMPOSE_DIR" start "${running_services[@]}"
  services_may_be_stopped=0
fi

"$RCLONE" copyto "$archive" "$REMOTE/homeassistant-${timestamp}.tar.gz"
archive_size="$(du -h "$archive" | awk '{print $1}')"

remote_listing="$("$RCLONE" lsf "$REMOTE/" --files-only)"
backup_files=()
while IFS= read -r name; do
  if [[ "$name" =~ ^homeassistant-[0-9]{8}T[0-9]{6}Z\.tar\.gz$ ]]; then
    backup_files+=("$name")
  fi
done <<< "$remote_listing"

if (( ${#backup_files[@]} > 3 )); then
  mapfile -t backup_files < <(printf '%s\n' "${backup_files[@]}" | sort)
  while (( ${#backup_files[@]} > 3 )); do
    oldest="${backup_files[0]}"
    "$RCLONE" --b2-hard-delete deletefile "$REMOTE/$oldest"
    log "PRUNED: oldest backup $oldest"
    backup_files=("${backup_files[@]:1}")
  done
fi

log "SUCCESS: backed up to $REMOTE/homeassistant-${timestamp}.tar.gz (size: $archive_size)"
