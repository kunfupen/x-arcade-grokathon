#!/usr/bin/env bash
# Deploy the offline demo to Fly.io.
#
#   deploy/fly/deploy.sh              stage, gate, and deploy
#   deploy/fly/deploy.sh --stage-only build the tree and stop before deploying
#
# The staging step is deploy/huggingface/stage.sh, unchanged. It is the single
# source of truth for what ships: it certifies decoy mp4s, refuses to build a
# media-less tree, and writes artifacts/media_manifest.json.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
config="$repo_root/deploy/fly/fly.toml"
stage_only=0
[[ "${1:-}" == "--stage-only" ]] && stage_only=1

if ! command -v flyctl >/dev/null 2>&1; then
  echo "flyctl is not installed. brew install flyctl" >&2
  exit 1
fi

if [[ "$stage_only" -eq 0 ]] && ! flyctl auth whoami >/dev/null 2>&1; then
  echo "Not logged in to Fly. Run: flyctl auth login" >&2
  exit 1
fi

staged="$(mktemp -d -t x-decoy-stage)"
trap 'rm -rf "$staged"' EXIT

echo "==> staging into $staged"
bash "$repo_root/deploy/huggingface/stage.sh" "$staged"

# Same gate the GitHub Action applies before uploading to a Space. A public
# demo is exactly where a leaked key hurts, and staging pulls from a working
# tree that may have had real credentials in it.
echo "==> scanning the staged tree for credentials"
if grep -rilE 'xai-[A-Za-z0-9]{20}|sk-[A-Za-z0-9]{20}|hf_[A-Za-z0-9]{20}' "$staged"; then
  echo "a credential-shaped string is in the staged tree; refusing to deploy" >&2
  exit 1
fi
echo "    clean"

if [[ "$stage_only" -eq 1 ]]; then
  # The EXIT trap would delete the tree we were asked to produce.
  keep="$repo_root/.fly-staged"
  rm -rf "$keep"
  cp -R "$staged" "$keep"
  echo "==> staged tree kept at $keep (not deployed)"
  exit 0
fi

# --ha=false is load-bearing, not a cost tweak. Fly provisions two machines by
# default; with rooms held in process memory and no shared store, a second
# machine would serve players a different game than the QR code sent them to.
echo "==> deploying to Fly"
flyctl deploy "$staged" \
  --config "$config" \
  --ha=false \
  --strategy immediate

echo "==> confirming exactly one machine"
flyctl scale count 1 --config "$config" --yes
flyctl status --config "$config"
