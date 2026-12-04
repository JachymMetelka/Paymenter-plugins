#!/usr/bin/env bash
set -euo pipefail

# Deploy Paymenter plugins to a remote server over SSH (rsync) or SFTP using password auth.
# Configuration can be supplied via environment variables or a gitignored .env file.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ -f "$REPO_ROOT/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "$REPO_ROOT/.env"
  set +a
fi

METHOD="rsync"
DRY_RUN=false
SKIP_LINT=false
SOURCE_DIR="${PAYMENTER_LOCAL_PATH:-$REPO_ROOT/extensions}"
REMOTE_DIR="${PAYMENTER_REMOTE_PATH:-}"

usage() {
  cat <<'EOF'
Usage: ./scripts/deploy.sh [options]

Options:
  --method <rsync|sftp>  Transfer method (default: rsync)
  --source <path>        Local plugins directory to upload (default: $PAYMENTER_LOCAL_PATH or ./extensions)
  --remote <path>        Remote Paymenter extensions directory (default: $PAYMENTER_REMOTE_PATH)
  --dry-run              Preview what would be uploaded without making changes (rsync only)
  --skip-lint            Skip PHP syntax checking before upload
  -h, --help             Show this help message

Required environment variables (or .env entries):
  PAYMENTER_SSH_HOST       Remote server hostname or IP
  PAYMENTER_SSH_USER       SSH/SFTP username
  PAYMENTER_SSH_PASSWORD   SSH/SFTP password
  PAYMENTER_REMOTE_PATH    Remote path (e.g. /var/www/paymenter/extensions)

Optional environment variables:
  PAYMENTER_SSH_PORT       SSH/SFTP port (default: 22)
  PAYMENTER_LOCAL_PATH     Local plugins directory (default: ./extensions)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --method)
      METHOD="${2:-}"
      shift 2
      ;;
    --source)
      SOURCE_DIR="${2:-}"
      shift 2
      ;;
    --remote)
      REMOTE_DIR="${2:-}"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --skip-lint)
      SKIP_LINT=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

: "${PAYMENTER_SSH_HOST:?PAYMENTER_SSH_HOST is required}"
: "${PAYMENTER_SSH_USER:?PAYMENTER_SSH_USER is required}"
: "${PAYMENTER_SSH_PASSWORD:?PAYMENTER_SSH_PASSWORD is required}"
: "${REMOTE_DIR:?PAYMENTER_REMOTE_PATH (or --remote) is required}"

SSH_PORT="${PAYMENTER_SSH_PORT:-22}"
HOST_KEY_CHECKING="${PAYMENTER_SSH_HOST_KEY_CHECKING:-accept-new}"

if [[ ! -d "$SOURCE_DIR" ]]; then
  echo "Source directory does not exist: $SOURCE_DIR" >&2
  exit 1
fi

if [[ "$SKIP_LINT" == false ]] && command -v php >/dev/null 2>&1; then
  echo "Checking PHP syntax in $SOURCE_DIR..."
  while IFS= read -r -d '' php_file; do
    php -l "$php_file" >/dev/null
  done < <(find "$SOURCE_DIR" -type f -name '*.php' -print0)
  echo "PHP syntax check passed."
fi

export SSHPASS="$PAYMENTER_SSH_PASSWORD"

case "$METHOD" in
  rsync)
    RSYNC_ARGS=(-avz --exclude='.git' --exclude='.env' --exclude='.DS_Store')
    if [[ "$DRY_RUN" == true ]]; then
      RSYNC_ARGS+=(--dry-run)
    fi
    echo "Uploading $SOURCE_DIR -> ${PAYMENTER_SSH_USER}@${PAYMENTER_SSH_HOST}:${REMOTE_DIR} via rsync (port ${SSH_PORT})..."
    sshpass -e rsync "${RSYNC_ARGS[@]}" \
      -e "ssh -p ${SSH_PORT} -o StrictHostKeyChecking=${HOST_KEY_CHECKING}" \
      "${SOURCE_DIR%/}/" \
      "${PAYMENTER_SSH_USER}@${PAYMENTER_SSH_HOST}:${REMOTE_DIR%/}/"
    ;;
  sftp)
    if [[ "$DRY_RUN" == true ]]; then
      echo "--dry-run is only supported with --method rsync." >&2
      exit 1
    fi
    echo "Uploading $SOURCE_DIR -> ${PAYMENTER_SSH_USER}@${PAYMENTER_SSH_HOST}:${REMOTE_DIR} via sftp (port ${SSH_PORT})..."
    sshpass -e sftp -P "${SSH_PORT}" -o "StrictHostKeyChecking=${HOST_KEY_CHECKING}" -b - \
      "${PAYMENTER_SSH_USER}@${PAYMENTER_SSH_HOST}" <<EOF
cd ${REMOTE_DIR}
put -r ${SOURCE_DIR%/}/.
EOF
    ;;
  *)
    echo "Unsupported method: $METHOD (expected 'rsync' or 'sftp')" >&2
    exit 1
    ;;
esac

echo "Deployment complete."
