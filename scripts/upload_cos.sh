#!/usr/bin/env bash
# Upload file to Tencent COS
# Usage: bash upload_cos.sh <local_file> [cos_key]
# COS_KEY defaults to filename if not provided
#
# Required env vars or config:
#   COS_SECRET_ID, COS_SECRET_KEY, COS_BUCKET, COS_REGION
#   Or configure in scripts/cos_config.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/cos_config.sh"

# Load config if exists
if [ -f "$CONFIG_FILE" ]; then
  # shellcheck source=scripts/cos_config.sh
  source "$CONFIG_FILE"
fi

FILE_PATH="${1:?Usage: upload_cos.sh <local_file> [cos_key]}"
COS_KEY="${2:-$(basename "$FILE_PATH")}"

# Credentials from env or config
SECRET_ID="${COS_SECRET_ID:-}"
SECRET_KEY="${COS_SECRET_KEY:-}"
BUCKET="${COS_BUCKET:-}"
REGION="${COS_REGION:-}"

if [ -z "$SECRET_ID" ] || [ -z "$SECRET_KEY" ] || [ -z "$BUCKET" ] || [ -z "$REGION" ]; then
  echo "ERROR: Missing COS credentials. Set in env or scripts/cos_config.sh" >&2
  echo "Required: COS_SECRET_ID, COS_SECRET_KEY, COS_BUCKET, COS_REGION" >&2
  exit 1
fi

# Upload via Python + qcloud_cos SDK
python3 - "${FILE_PATH}" "${COS_KEY}" "${SECRET_ID}" "${SECRET_KEY}" "${BUCKET}" "${REGION}" << 'PYEOF'
import sys
from qcloud_cos import CosConfig, cos_client

file_path = sys.argv[1]
cos_key = sys.argv[2]
secret_id = sys.argv[3]
secret_key = sys.argv[4]
bucket = sys.argv[5]
region = sys.argv[6]

config = CosConfig(
    Region=region,
    SecretId=secret_id,
    SecretKey=secret_key,
    Scheme='https'
)
client = cos_client.CosS3Client(config)

# Determine content type
import mimetypes
content_type = mimetypes.guess_type(file_path)[0] or 'application/octet-stream'

with open(file_path, 'rb') as f:
    response = client.put_object(
        Bucket=bucket,
        Body=f,
        Key=cos_key,
        ContentType=content_type
    )

# Build CDN URL (standard format)
cdn_base = f"https://{bucket}.cos.{region}.myqcloud.com"
print(f"{cdn_base}/{cos_key}")
PYEOF
