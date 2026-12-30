#!/usr/bin/env python3
"""Envia um .aab para a faixa de teste interno do Google Play.

Usa a Google Play Developer API com uma conta de serviço (JSON) que tenha
acesso ao app no Play Console. A chave nunca fica no repositório:

    export PLAY_SERVICE_ACCOUNT_JSON=~/.lumen/play-service-account.json
    python3 tool/upload_play_internal.py release/Lumen-0.7.6-17.aab

Só biblioteca padrão do Python + `openssl` (assinatura RS256 do JWT).
"""

import base64
import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

PACKAGE = "dev.prism.lumen"
TRACK = "internal"
API = "https://androidpublisher.googleapis.com/androidpublisher/v3"
UPLOAD = "https://androidpublisher.googleapis.com/upload/androidpublisher/v3"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def access_token(sa: dict) -> str:
    now = int(time.time())
    header = b64url(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    claims = b64url(json.dumps({
        "iss": sa["client_email"],
        "scope": SCOPE,
        "aud": sa["token_uri"],
        "iat": now,
        "exp": now + 3600,
    }).encode())
    signing_input = f"{header}.{claims}".encode()
    with tempfile.NamedTemporaryFile("w", delete=False) as key:
        key.write(sa["private_key"])
        key_path = key.name
    try:
        signature = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", key_path],
            input=signing_input, capture_output=True, check=True,
        ).stdout
    finally:
        os.remove(key_path)
    jwt = f"{header}.{claims}.{b64url(signature)}"
    body = urllib.parse.urlencode({
        "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
        "assertion": jwt,
    }).encode()
    return request("POST", sa["token_uri"], body,
                   {"Content-Type": "application/x-www-form-urlencoded"})["access_token"]


def request(method, url, body=None, headers=None):
    req = urllib.request.Request(url, data=body, method=method, headers=headers or {})
    try:
        with urllib.request.urlopen(req, timeout=600) as resp:
            raw = resp.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        sys.exit(f"Play API {method} {url} -> {e.code}: {e.read().decode()[:800]}")


def main():
    if len(sys.argv) != 2 or not sys.argv[1].endswith(".aab"):
        sys.exit("uso: upload_play_internal.py caminho/do/app.aab")
    aab = sys.argv[1]
    sa_path = os.path.expanduser(os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", ""))
    if not sa_path or not os.path.isfile(sa_path):
        sys.exit("Defina PLAY_SERVICE_ACCOUNT_JSON com o caminho do JSON da conta de serviço.")
    with open(sa_path) as f:
        sa = json.load(f)

    token = access_token(sa)
    auth = {"Authorization": f"Bearer {token}"}
    edit = request("POST", f"{API}/applications/{PACKAGE}/edits", b"{}",
                   {**auth, "Content-Type": "application/json"})["id"]
    print(f"Edição aberta: {edit}")

    with open(aab, "rb") as f:
        data = f.read()
    bundle = request("POST",
                     f"{UPLOAD}/applications/{PACKAGE}/edits/{edit}/bundles?uploadType=media",
                     data, {**auth, "Content-Type": "application/octet-stream"})
    code = bundle["versionCode"]
    print(f"Bundle enviado: versionCode {code}")

    track = {"track": TRACK, "releases": [{"versionCodes": [str(code)], "status": "completed"}]}
    request("PUT", f"{API}/applications/{PACKAGE}/edits/{edit}/tracks/{TRACK}",
            json.dumps(track).encode(), {**auth, "Content-Type": "application/json"})
    request("POST", f"{API}/applications/{PACKAGE}/edits/{edit}:commit", b"",
            auth)
    print(f"Publicado no teste interno: versionCode {code}")


if __name__ == "__main__":
    main()
