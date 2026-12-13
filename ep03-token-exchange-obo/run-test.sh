#!/usr/bin/env bash
# Episódio 3 — Token exchange / On-Behalf-Of fecha a segunda pergunta.
# Reproduz o teste exato do artigo: cria um usuário "atendente-joao" com
# papel "atendente-nivel-1", pega um token dele via agente-atendimento
# (representa o chat autenticando o atendente), e troca esse token
# (token exchange, RFC 8693) por um novo com audiência agente-faturamento —
# preservando sub + role do atendente original.
set -euo pipefail

BASE="http://localhost:8089"

py() { python3 "$@" 2>/dev/null || python "$@"; }

echo "== aguardando Keycloak subir =="
for i in $(seq 1 30); do
  code=$(curl -s -o /dev/null -w "%{http_code}" "$BASE/realms/master" || true)
  [ "$code" = "200" ] && break
  sleep 3
done

echo "== pegando token admin =="
ADMIN_TOKEN=$(curl -s -X POST "$BASE/realms/master/protocol/openid-connect/token" \
  -d "username=admin&password=admin&grant_type=password&client_id=admin-cli" \
  | py -c "import sys,json; print(json.load(sys.stdin)['access_token'])")

echo "== criando realm, role, usuário atendente-joao =="
curl -s -X POST "$BASE/admin/realms" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"realm":"li-demo","enabled":true}' > /dev/null

curl -s -X POST "$BASE/admin/realms/li-demo/roles" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"name":"atendente-nivel-1"}' > /dev/null

curl -s -X POST "$BASE/admin/realms/li-demo/users" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{
    "username": "atendente-joao", "enabled": true, "firstName": "Joao", "lastName": "Silva",
    "email": "atendente-joao@li-demo.local", "emailVerified": true,
    "credentials": [{"type": "password", "value": "senha123", "temporary": false}]
  }' > /dev/null

USER_ID=$(curl -s "$BASE/admin/realms/li-demo/users?username=atendente-joao" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | py -c "import sys,json; print(json.load(sys.stdin)[0]['id'])")

ROLE_JSON=$(curl -s "$BASE/admin/realms/li-demo/roles/atendente-nivel-1" -H "Authorization: Bearer $ADMIN_TOKEN")
curl -s -X POST "$BASE/admin/realms/li-demo/users/$USER_ID/role-mappings/realm" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d "[$ROLE_JSON]" > /dev/null

echo "== criando clients agente-atendimento e agente-faturamento =="
curl -s -X POST "$BASE/admin/realms/li-demo/clients" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{
    "clientId": "agente-atendimento", "enabled": true, "publicClient": false,
    "directAccessGrantsEnabled": true, "standardFlowEnabled": false,
    "secret": "segredo-atendimento-123", "serviceAccountsEnabled": true
  }' > /dev/null

curl -s -X POST "$BASE/admin/realms/li-demo/clients" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{
    "clientId": "agente-faturamento", "enabled": true, "publicClient": false,
    "serviceAccountsEnabled": true, "standardFlowEnabled": false,
    "secret": "segredo-faturamento-123"
  }' > /dev/null

ATENDIMENTO_UUID=$(curl -s "$BASE/admin/realms/li-demo/clients?clientId=agente-atendimento" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | py -c "import sys,json; print(json.load(sys.stdin)[0]['id'])")
FATURAMENTO_UUID=$(curl -s "$BASE/admin/realms/li-demo/clients?clientId=agente-faturamento" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | py -c "import sys,json; print(json.load(sys.stdin)[0]['id'])")

echo "== habilitando permissão de token exchange no agente-faturamento =="
PERM_JSON=$(curl -s -X PUT "$BASE/admin/realms/li-demo/clients/$FATURAMENTO_UUID/management/permissions" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"enabled": true}')
TOKEN_EXCHANGE_PERM_ID=$(echo "$PERM_JSON" | py -c "import sys,json; print(json.load(sys.stdin)['scopePermissions']['token-exchange'])")

RM_UUID=$(curl -s "$BASE/admin/realms/li-demo/clients?clientId=realm-management" \
  -H "Authorization: Bearer $ADMIN_TOKEN" | py -c "import sys,json; print(json.load(sys.stdin)[0]['id'])")

POLICY_ID=$(curl -s -X POST "$BASE/admin/realms/li-demo/clients/$RM_UUID/authz/resource-server/policy/client" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d "{\"name\": \"allow-agente-atendimento-exchange\", \"clients\": [\"$ATENDIMENTO_UUID\"]}" \
  | py -c "import sys,json; print(json.load(sys.stdin)['id'])")

CURRENT_PERM=$(curl -s "$BASE/admin/realms/li-demo/clients/$RM_UUID/authz/resource-server/permission/$TOKEN_EXCHANGE_PERM_ID" \
  -H "Authorization: Bearer $ADMIN_TOKEN")
UPDATED_PERM=$(echo "$CURRENT_PERM" | py -c "
import sys, json
p = json.load(sys.stdin)
p['policies'] = ['$POLICY_ID']
print(json.dumps(p))
")
curl -s -X PUT "$BASE/admin/realms/li-demo/clients/$RM_UUID/authz/resource-server/permission/scope/$TOKEN_EXCHANGE_PERM_ID" \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d "$UPDATED_PERM" > /dev/null

echo
echo "== PASSO 1: token original do atendente (via agente-atendimento) =="
SUBJECT_TOKEN=$(curl -s -X POST "$BASE/realms/li-demo/protocol/openid-connect/token" \
  -d "grant_type=password&client_id=agente-atendimento&client_secret=segredo-atendimento-123&username=atendente-joao&password=senha123" \
  | py -c "import sys,json; print(json.load(sys.stdin)['access_token'])")
echo "$SUBJECT_TOKEN" | cut -d. -f2 | py -c "
import sys, base64, json
s = sys.stdin.read().strip(); s += '=' * (-len(s) % 4)
print(json.dumps(json.loads(base64.urlsafe_b64decode(s)), indent=2, ensure_ascii=False))
"

echo
echo "== PASSO 2: token exchange (audiência = agente-faturamento) =="
curl -s -X POST "$BASE/realms/li-demo/protocol/openid-connect/token" \
  -d "grant_type=urn:ietf:params:oauth:grant-type:token-exchange&client_id=agente-atendimento&client_secret=segredo-atendimento-123&subject_token=$SUBJECT_TOKEN&requested_token_type=urn:ietf:params:oauth:token-type:access_token&audience=agente-faturamento" \
  | py -c "import sys,json; print(json.load(sys.stdin)['access_token'])" \
  | cut -d. -f2 | py -c "
import sys, base64, json
s = sys.stdin.read().strip(); s += '=' * (-len(s) % 4)
print(json.dumps(json.loads(base64.urlsafe_b64decode(s)), indent=2, ensure_ascii=False))
"
