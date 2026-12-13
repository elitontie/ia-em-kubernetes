#!/usr/bin/env bash
# Episódio 2 — OIDC dá identidade real ao agente de faturamento.
# Reproduz o teste exato usado no artigo: cria um client "agente-faturamento"
# com credenciais de serviço, pega um access_token via client_credentials e
# decodifica o payload (iss, sub, azp — identidade verificável, não mais
# "confiança implícita").
set -euo pipefail

BASE="http://localhost:8089"

echo "== aguardando Keycloak subir =="
for i in $(seq 1 30); do
  code=$(curl -s -o /dev/null -w "%{http_code}" "$BASE/realms/master" || true)
  [ "$code" = "200" ] && break
  sleep 3
done

echo "== pegando token admin =="
ADMIN_TOKEN=$(curl -s -X POST "$BASE/realms/master/protocol/openid-connect/token" \
  -d "username=admin&password=admin&grant_type=password&client_id=admin-cli" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")

echo "== criando realm li-demo =="
curl -s -X POST "$BASE/admin/realms" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"realm":"li-demo","enabled":true}'

echo "== criando client agente-faturamento (service account) =="
curl -s -X POST "$BASE/admin/realms/li-demo/clients" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{
    "clientId": "agente-faturamento",
    "enabled": true,
    "publicClient": false,
    "serviceAccountsEnabled": true,
    "standardFlowEnabled": false,
    "directAccessGrantsEnabled": false,
    "secret": "segredo-do-agente-123"
  }'

echo "== pegando token do agente de faturamento (client_credentials) =="
TOKEN=$(curl -s -X POST "$BASE/realms/li-demo/protocol/openid-connect/token" \
  -d "grant_type=client_credentials&client_id=agente-faturamento&client_secret=segredo-do-agente-123" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")

echo
echo "== payload decodificado do access_token =="
echo "$TOKEN" | cut -d. -f2 | python3 -c "
import sys, base64, json
s = sys.stdin.read().strip()
s += '=' * (-len(s) % 4)
print(json.dumps(json.loads(base64.urlsafe_b64decode(s)), indent=2, ensure_ascii=False))
"
