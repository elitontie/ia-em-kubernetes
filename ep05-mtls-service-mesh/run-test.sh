#!/usr/bin/env bash
# Episódio 5 — mTLS/service mesh: a mesma identidade (SVID) do episódio 4
# também fecha o canal de transporte entre dois serviços reais.
#
# Primeiro teste da série com DOIS serviços de verdade conversando (não só
# infraestrutura isolada): um "agente de faturamento" (servidor HTTPS com
# mTLS) e um "agente de atendimento" (cliente HTTPS com certificado
# próprio). Também inclui um terceiro serviço, "agente de relatórios", com
# identidade SPIRE válida mas SEM autorização pra chamar o faturamento —
# prova que mTLS sozinho só autentica "alguém do meu domínio de confiança",
# não autoriza uma ação específica (isso é o gancho pro episódio 6, RBAC).
#
# Mesmo requisito do episódio 4: Docker Engine nativo (não Docker Desktop).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMG=python:3.12-slim
PIP_INSTALL="pip install --quiet --no-input cryptography"

echo "== limpando ambiente anterior =="
docker rm -f li-demo-spire-server li-demo-spire-agent li-demo-faturamento \
  li-demo-fetch-faturamento li-demo-fetch-atendimento li-demo-fetch-relatorios \
  li-demo-client-atendimento li-demo-client-relatorios 2>/dev/null || true
docker network rm li-demo-mesh-net 2>/dev/null || true
docker volume rm spire-agent-socket svid-faturamento svid-atendimento svid-relatorios 2>/dev/null || true
docker network create li-demo-mesh-net

echo "== subindo SPIRE server =="
docker run -d --name li-demo-spire-server --network li-demo-mesh-net \
  -v "$SCRIPT_DIR/server-conf:/opt/spire/conf/server" \
  -v "$SCRIPT_DIR/data:/opt/spire/data" \
  ghcr.io/spiffe/spire-server:1.9.6 \
  -config /opt/spire/conf/server/server.conf
sleep 5

echo "== gerando join token e subindo SPIRE agent =="
JOIN_TOKEN=$(docker exec li-demo-spire-server bin/spire-server token generate \
  -spiffeID spiffe://ia-em-kubernetes.local/node-mesh | sed -n 's/^Token: //p')

docker volume create spire-agent-socket
docker run -d --name li-demo-spire-agent --network li-demo-mesh-net \
  --pid=host \
  -v "$SCRIPT_DIR/agent-conf:/opt/spire/conf/agent" \
  -v "$SCRIPT_DIR/agent-data:/opt/spire/data" \
  -v spire-agent-socket:/tmp/spire-agent/public \
  -v /var/run/docker.sock:/var/run/docker.sock \
  ghcr.io/spiffe/spire-agent:1.9.6 \
  -config /opt/spire/conf/agent/agent.conf -joinToken "$JOIN_TOKEN"
sleep 6

echo "== registrando as 3 identidades (atendimento, faturamento, relatórios) =="
for workload in agente-atendimento agente-faturamento agente-relatorios; do
  docker exec li-demo-spire-server bin/spire-server entry create \
    -parentID "spiffe://ia-em-kubernetes.local/spire/agent/join_token/$JOIN_TOKEN" \
    -spiffeID "spiffe://ia-em-kubernetes.local/$workload" \
    -selector "docker:label:workload:$workload"
done
sleep 5

fetch_svid () {
  local workload="$1" vol="$2"
  docker volume create "$vol" >/dev/null
  docker run --rm --name "li-demo-fetch-$workload" --network li-demo-mesh-net \
    --label "workload=$workload" \
    -v spire-agent-socket:/tmp/spire-agent/public:ro \
    -v "$vol:/svid" \
    --entrypoint /opt/spire/bin/spire-agent \
    ghcr.io/spiffe/spire-agent:1.9.6 \
    api fetch x509 -write /svid -socketPath /tmp/spire-agent/public/api.sock
}

echo "== buscando SVID do agente de faturamento =="
fetch_svid agente-faturamento svid-faturamento

echo "== subindo o agente de faturamento (servidor HTTPS com mTLS) =="
docker run -d --name li-demo-faturamento --network li-demo-mesh-net \
  -v svid-faturamento:/svid:ro \
  -v "$SCRIPT_DIR/services:/app:ro" \
  "$IMG" sh -c "$PIP_INSTALL && python /app/faturamento_server.py"
sleep 4
docker logs li-demo-faturamento 2>&1 | tail -5

echo "== buscando SVID do agente de atendimento (autorizado) =="
fetch_svid agente-atendimento svid-atendimento

echo "== TESTE 1: agente de atendimento chama o faturamento (deve ser ACEITO) =="
docker run --rm --name li-demo-client-atendimento --network li-demo-mesh-net \
  -v svid-atendimento:/svid:ro \
  -v "$SCRIPT_DIR/services:/app:ro" \
  "$IMG" sh -c "$PIP_INSTALL -q && python /app/atendimento_client.py li-demo-faturamento"

echo
echo "== buscando SVID do agente de relatórios (identidade válida, SEM autorização) =="
fetch_svid agente-relatorios svid-relatorios

echo "== TESTE 2: agente de relatórios chama o faturamento (deve ser REJEITADO) =="
docker run --rm --name li-demo-client-relatorios --network li-demo-mesh-net \
  -v svid-relatorios:/svid:ro \
  -v "$SCRIPT_DIR/services:/app:ro" \
  "$IMG" sh -c "$PIP_INSTALL -q && python /app/atendimento_client.py li-demo-faturamento" || true

echo
echo "== logs do servidor (confirma os dois eventos) =="
docker logs li-demo-faturamento 2>&1 | tail -6

echo
echo "== limpando =="
docker rm -f li-demo-spire-server li-demo-spire-agent li-demo-faturamento
docker network rm li-demo-mesh-net
docker volume rm spire-agent-socket svid-faturamento svid-atendimento svid-relatorios
