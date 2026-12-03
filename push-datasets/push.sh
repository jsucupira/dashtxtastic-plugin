#!/usr/bin/env bash
# Pushes every *.json file in a directory to Dashtxtastic as a named dataset.
# File stem is the dataset name. Never prints the API key.
set -euo pipefail

BASE_URL="${DTX_BASE_URL:-https://dashtxtastic.com}"
BASE_URL="${BASE_URL%/}"
PROJECT_ID="${DTX_PROJECT_ID:-}"
DATASETS_DIR="${DTX_DATASETS_DIR:-}"

RESPONSE_BODY="$(mktemp)"
trap 'rm -f "$RESPONSE_BODY"' EXIT

fail() {
  echo "::error::$1" >&2
  exit 1
}

api_put() {
  local path="$1" file="$2"
  curl -sS -o "$RESPONSE_BODY" -w '%{http_code}' -X PUT \
    -H "Authorization: Bearer ${DTX_API_KEY}" \
    -H "Accept: application/json" \
    -H "Content-Type: application/json" \
    --data-binary @"$file" \
    "${BASE_URL}${path}"
}

fail_with_response() {
  local action="$1" status="$2" message
  message="$(jq -r '.message // .error // empty' "$RESPONSE_BODY" 2>/dev/null || true)"
  fail "${action} failed with HTTP ${status}: ${message:-no error message returned}"
}

command -v jq >/dev/null 2>&1 || fail "jq is required on the runner."
[[ -n "${DTX_API_KEY:-}" ]] || fail "api-key is empty. Pass it from a repository secret."
[[ -n "$PROJECT_ID" ]] || fail "project-id is required."
[[ "$PROJECT_ID" =~ ^[0-9a-fA-F-]{36}$ ]] || fail "project-id must be a GUID."
[[ -n "$DATASETS_DIR" ]] || fail "datasets-dir is required."
[[ -d "$DATASETS_DIR" ]] || fail "datasets-dir '${DATASETS_DIR}' does not exist."

shopt -s nullglob
files=("$DATASETS_DIR"/*.json)
(( ${#files[@]} > 0 )) || fail "No *.json files found in '${DATASETS_DIR}'."

pushed=0
for file in "${files[@]}"; do
  name="$(basename "$file" .json)"
  [[ "$name" =~ ^[a-z][a-z0-9-]{0,62}$ ]] \
    || fail "Dataset file '${file}' must be named like a dataset (^[a-z][a-z0-9-]{0,62}$.json)."

  echo "Pushing dataset '${name}' from ${file}."
  status="$(api_put "/api/v1/projects/${PROJECT_ID}/datasets/${name}" "$file")"
  [[ "$status" == "200" ]] || fail_with_response "PUT dataset ${name}" "$status"
  pushed=$((pushed + 1))
done

echo "Pushed ${pushed} dataset(s) to project ${PROJECT_ID}."
