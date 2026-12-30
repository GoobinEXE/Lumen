#!/usr/bin/env bash
# Envia um .ipa ao App Store Connect (TestFlight) com uma chave da API.
#
# A chave (.p8) fica fora do repositório, onde o altool procura:
#   ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8
#
#   export ASC_KEY_ID=XXXXXXXXXX
#   export ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
#   tool/upload_testflight.sh release/Lumen-0.7.6-17.ipa
set -euo pipefail

IPA="${1:?uso: upload_testflight.sh caminho/do/app.ipa}"
: "${ASC_KEY_ID:?Defina ASC_KEY_ID (Key ID da chave da API do App Store Connect)}"
: "${ASC_ISSUER_ID:?Defina ASC_ISSUER_ID (Issuer ID do App Store Connect)}"

xcrun altool --upload-app --type ios --file "$IPA" \
  --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID" --output-format normal
echo "Enviado ao App Store Connect. O build aparece no TestFlight depois do processamento da Apple."
