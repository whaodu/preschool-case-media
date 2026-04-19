#!/usr/bin/env bash
# 一键为幼儿园案例生成所有素材
# 由 AI agent 调用，传入 JSON 格式的素材规划
# Usage: bash generate_all.sh <plan.json> [output_dir]

set -euo pipefail

PLAN_FILE="${1:?Usage: generate_all.sh <plan.json> [output_dir]}"
OUTPUT_DIR="${2:-./case_output}"
SKILLS_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# Create output directory
mkdir -p "$OUTPUT_DIR"

# Read plan and generate each item
ITEMS=$(jq -c '.items[]' "$PLAN_FILE")

echo "["
FIRST=true
while IFS= read -r item; do
  TYPE=$(echo "$item" | jq -r '.type')
  PROMPT=$(echo "$item" | jq -r '.prompt')
  NAME=$(echo "$item" | jq -r '.name // "unnamed"')
  
  # Sanitize name for filename
  SAFE_NAME=$(echo "$NAME" | tr ' ' '_' | tr -cd '[:alnum:]_')
  
  if [ "$FIRST" = true ]; then FIRST=false; else echo ","; fi
  
  if [ "$TYPE" = "image" ]; then
    RESULT=$(bash "$SKILLS_DIR/../volc-image-gen/scripts/generate.sh" "$PROMPT" "2048x2048" "$OUTPUT_DIR/${SAFE_NAME}.png" 2>/dev/null || echo "FAILED")
    echo "$item" | jq --arg path "$OUTPUT_DIR/${SAFE_NAME}.png" --arg url "$RESULT" '. + {output_path: $path, output_url: $url}'
    
  elif [ "$TYPE" = "audio" ]; then
    VOICE=$(echo "$item" | jq -r '.voice // "7426720361732915209"')
    TEXT=$(echo "$item" | jq -r '.text // .prompt')
    RESULT=$(bash "$SKILLS_DIR/../volc-tts/scripts/tts.sh" "$TEXT" "$VOICE" "$OUTPUT_DIR/${SAFE_NAME}.mp3" 2>/dev/null || echo "FAILED")
    echo "$item" | jq --arg path "$OUTPUT_DIR/${SAFE_NAME}.mp3" '. + {output_path: $path}'
    
  elif [ "$TYPE" = "video" ]; then
    MODE=$(echo "$item" | jq -r '.mode // "text"')
    DURATION=$(echo "$item" | jq -r '.duration // 5')
    
    if [ "$MODE" = "image" ]; then
      IMAGE_URL=$(echo "$item" | jq -r '.image_url // empty')
      RESULT=$(bash "$SKILLS_DIR/../volc-video-gen/scripts/generate_video.sh" image "$PROMPT" "$IMAGE_URL" "$DURATION" 2>/dev/null || echo "FAILED")
    else
      RESULT=$(bash "$SKILLS_DIR/../volc-video-gen/scripts/generate_video.sh" text "$PROMPT" "$DURATION" 2>/dev/null || echo "FAILED")
    fi
    echo "$item" | jq --arg url "$RESULT" '. + {output_url: $url}'
  fi
  
done <<< "$ITEMS"
echo "]"
