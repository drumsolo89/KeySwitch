#!/usr/bin/env bash
set -euo pipefail

SIGN_DIR="$HOME/Library/Application Support/KeySwitch/DevSigning"
KEYCHAIN="$SIGN_DIR/keyswitch-dev.keychain-db"
CERT="$SIGN_DIR/keyswitch-dev.cert.pem"
KEY="$SIGN_DIR/keyswitch-dev.key.pem"
IDENTITY="KeySwitch Local Development"

mkdir -p "$SIGN_DIR"
chmod 700 "$SIGN_DIR"

identity_is_ready() {
  [[ -f "$KEYCHAIN" ]] &&
    security unlock-keychain -p '' "$KEYCHAIN" >/dev/null 2>&1 &&
    security find-identity -v -p codesigning "$KEYCHAIN" 2>/dev/null |
      grep -Fq "\"$IDENTITY\""
}

if identity_is_ready; then
  chmod 600 "$KEY" "$KEYCHAIN"
  printf 'identity ready: %s\n' "$IDENTITY"
  exit 0
fi

if [[ ! -f "$CERT" || ! -f "$KEY" ]]; then
  rm -f "$CERT" "$KEY"
  cat > /tmp/keyswitch-openssl.cnf <<'EOF'
[req]
distinguished_name = dn
x509_extensions = extensions
prompt = no
[dn]
CN = KeySwitch Local Development
O = KeySwitch
[extensions]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = codeSigning
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer
EOF

  openssl req \
    -new \
    -newkey rsa:2048 \
    -nodes \
    -x509 \
    -days 3650 \
    -config /tmp/keyswitch-openssl.cnf \
    -keyout "$KEY" \
    -out "$CERT"
fi
chmod 600 "$KEY"

# Rebuild only the keychain. Existing certificate material is reused so the
# app keeps the same designated requirement and macOS privacy permissions.
rm -f "$KEYCHAIN"
security create-keychain -p '' "$KEYCHAIN"
security unlock-keychain -p '' "$KEYCHAIN"
security import "$CERT" -k "$KEYCHAIN" -T /usr/bin/codesign
security import "$KEY" -k "$KEYCHAIN" -P '' -T /usr/bin/codesign
security set-key-partition-list -S apple-tool:,apple: -s -k '' "$KEYCHAIN" >/dev/null
security add-trusted-cert -d -r trustRoot -p codeSign -k "$KEYCHAIN" "$CERT"
chmod 600 "$KEYCHAIN"

security find-identity -v -p codesigning "$KEYCHAIN" | grep -F "\"$IDENTITY\""
