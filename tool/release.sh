#!/usr/bin/env bash
# Build de loja de ponta a ponta: confere, gera AAB/APK/IPA em release/ e
# envia ao teste interno do Google Play e ao TestFlight quando as chaves
# existem (ver tool/upload_play_internal.py e tool/upload_testflight.sh).
#
#   tool/release.sh          # gera e envia o que tiver chave
#   tool/release.sh --no-upload
set -euo pipefail
cd "$(dirname "$0")/.."

# Caminhos das chaves de envio, fora do repositório (nunca o conteúdo delas).
if [[ -f "$HOME/.lumen/release.env" ]]; then
  # shellcheck disable=SC1091
  source "$HOME/.lumen/release.env"
fi

VERSION=$(grep '^version:' pubspec.yaml | awk '{print $2}')
NAME="Lumen-${VERSION/+/-}"
echo "== Lumen $VERSION"

flutter analyze
flutter test

flutter build appbundle --release
# O APK é o do site do Prism: com a flag, ele procura versão nova
# (lib/features/app_update). O AAB da Play fica sem ela.
flutter build apk --release --dart-define=LUMEN_SIDELOAD=true
# Perfis de loja do app e do widget declarados à mão: o Xcode não precisa de
# conta aberta.
flutter build ipa --release --export-options-plist=ios/ExportOptions.plist

mkdir -p release
cp build/app/outputs/bundle/release/app-release.aab "release/$NAME.aab"
cp build/app/outputs/flutter-apk/app-release.apk "release/$NAME.apk"
cp build/ios/ipa/Lumen.ipa "release/$NAME.ipa"
echo "Arquivos em release/$NAME.{aab,apk,ipa}"

[[ "${1:-}" == "--no-upload" ]] && exit 0

if [[ -n "${PLAY_SERVICE_ACCOUNT_JSON:-}" ]]; then
  python3 tool/upload_play_internal.py "release/$NAME.aab"
else
  echo "Play: sem PLAY_SERVICE_ACCOUNT_JSON, envio pulado."
fi

if [[ -n "${ASC_KEY_ID:-}" && -n "${ASC_ISSUER_ID:-}" ]]; then
  tool/upload_testflight.sh "release/$NAME.ipa"
else
  echo "TestFlight: sem ASC_KEY_ID/ASC_ISSUER_ID, envio pulado."
fi
