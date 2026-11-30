#!/usr/bin/env bash
# Creates a dedicated release key outside the repo and uploads it to the repo's Actions secrets.
# Usage: bash setup-release-signing.sh <key-dir-name> "<Signer CN>" <owner/repo>
#   e.g. bash setup-release-signing.sh .myapp "MyApp" me/myapp
# Re-running keeps an existing key (never replace it: installed apps could no longer update).
set -euo pipefail
DIR="$HOME/${1:?key dir name, e.g. .myapp}"; CN="${2:?signer CN}"; REPO="${3:?owner/repo}"
KEYTOOL="${JAVA_HOME:+$JAVA_HOME/bin/}keytool"
mkdir -p "$DIR" && chmod 700 "$DIR"
if [ ! -f "$DIR/release.jks" ]; then
  PW=$(openssl rand -base64 24 | tr -d '/+=' | cut -c1-24)
  "$KEYTOOL" -genkeypair -keystore "$DIR/release.jks" -storetype PKCS12 -alias release \
    -keyalg RSA -keysize 4096 -validity 36500 -storepass "$PW" -keypass "$PW" -dname "CN=$CN" >/dev/null
  printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=release\nkeyPassword=%s\n' "$DIR/release.jks" "$PW" "$PW" > "$DIR/keystore.properties"
  echo "Created $DIR/release.jks — BACK IT UP (losing it forces every user to reinstall)."
else
  echo "Keeping existing $DIR/release.jks"
fi
chmod 600 "$DIR"/*
prop() { grep "^$1=" "$DIR/keystore.properties" | cut -d= -f2- | tr -d '\n'; }
# Values go through stdin: never printed, never in shell history.
base64 -i "$DIR/release.jks" | tr -d '\n' | gh secret set RELEASE_KEYSTORE_BASE64 -R "$REPO"
prop storePassword | gh secret set RELEASE_KEYSTORE_PASSWORD -R "$REPO"
prop keyPassword   | gh secret set RELEASE_KEY_PASSWORD -R "$REPO"
prop keyAlias      | gh secret set RELEASE_KEY_ALIAS -R "$REPO"
gh secret list -R "$REPO"
