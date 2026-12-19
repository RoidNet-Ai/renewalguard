#!/usr/bin/env bash
# Fetches android/app/google-services.json from the Firebase Management API.
# Needs env FIREBASE_SA_JSON (service account key). Never prints the key or the file.
set -euo pipefail
PROJECT="${FIREBASE_PROJECT:-roidnet-ai}"
PKG="${ANDROID_PACKAGE:-com.roidnet.invoice}"
: "${FIREBASE_SA_JSON:?FIREBASE_SA_JSON secret is missing}"
KEY="$(mktemp)"
trap 'rm -f "$KEY"' EXIT
printf '%s' "$FIREBASE_SA_JSON" > "$KEY"
gcloud auth activate-service-account --key-file="$KEY" >/dev/null 2>&1
TOKEN=$(gcloud auth print-access-token)
echo "::add-mask::$TOKEN"
API=https://firebase.googleapis.com/v1beta1
APP=$(curl -fsS -H "Authorization: Bearer $TOKEN" "$API/projects/$PROJECT/androidApps" \
  | jq -r --arg p "$PKG" '[.apps[]? | select(.packageName==$p) | .appId][0] // empty')
[ -n "$APP" ] || { echo "Android app $PKG is not registered in Firebase project $PROJECT"; exit 1; }
curl -fsS -H "Authorization: Bearer $TOKEN" "$API/projects/$PROJECT/androidApps/$APP/config" \
  | jq -r '.configFileContents' | base64 -d > android/app/google-services.json
jq -e --arg p "$PKG" '.client[0].client_info.android_client_info.package_name == $p' android/app/google-services.json >/dev/null
echo "google-services.json written for $PKG (project $PROJECT)"
