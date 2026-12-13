#!/usr/bin/env bash
# Episódio 4 — SPIFFE/SPIRE resolve o "secret zero".
# Reproduz o teste exato do artigo: registra uma regra "qualquer container
# com a label workload=agente-atendimento recebe essa identidade", sobe um
# container SEPARADO do agent com essa label, e busca o SVID — sem nenhum
# segredo configurado em lugar nenhum.
#
# IMPORTANTE (Windows): isso precisa de um Docker Engine nativo de verdade,
# não o Docker Desktop. A atestação cross-container depende do agent
# conseguir ver o PID real do processo que está chamando, e o Docker Desktop
# para Windows não propaga isso corretamente entre containers separados.
# Rode isto dentro de uma distro WSL2 com docker-ce instalado nativamente
# (`sudo apt install docker.io` ou docker-ce oficial), não com a integração
# WSL do Docker Desktop. Confirme com: docker info | grep "Operating System"
# — se aparecer "Docker Desktop (containerized)", ainda é o motor errado.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "== limpando ambiente anterior =="
docker rm -f li-demo-spire-server li-demo-spire-agent li-demo-workload 2>/dev/null || true
docker network rm li-demo-spire-net 2>/dev/null || true
docker volume rm spire-agent-socket 2>/dev/null || true
docker network create li-demo-spire-net

echo "== subindo SPIRE server =="
docker run -d --name li-demo-spire-server --network li-demo-spire-net \
  -v "$SCRIPT_DIR/server-conf:/opt/spire/conf/server" \
  -v "$SCRIPT_DIR/data:/opt/spire/data" \
  ghcr.io/spiffe/spire-server:1.9.6 \
  -config /opt/spire/conf/server/server.conf
sleep 5

echo "== gerando join token =="
JOIN_TOKEN=$(docker exec li-demo-spire-server bin/spire-server token generate \
  -spiffeID spiffe://ia-em-kubernetes.local/agente-atendimento-node | sed -n 's/^Token: //p')
echo "JOIN_TOKEN=$JOIN_TOKEN"

echo "== subindo SPIRE agent (acesso ao docker.sock + pid=host) =="
docker volume create spire-agent-socket
docker run -d --name li-demo-spire-agent --network li-demo-spire-net \
  --pid=host \
  -v "$SCRIPT_DIR/agent-conf:/opt/spire/conf/agent" \
  -v "$SCRIPT_DIR/agent-data:/opt/spire/data" \
  -v spire-agent-socket:/tmp/spire-agent/public \
  -v /var/run/docker.sock:/var/run/docker.sock \
  ghcr.io/spiffe/spire-agent:1.9.6 \
  -config /opt/spire/conf/agent/agent.conf -joinToken "$JOIN_TOKEN"
sleep 6

echo "== registrando entrada: label do container -> identidade =="
docker exec li-demo-spire-server bin/spire-server entry create \
  -parentID "spiffe://ia-em-kubernetes.local/spire/agent/join_token/$JOIN_TOKEN" \
  -spiffeID "spiffe://ia-em-kubernetes.local/agente-atendimento" \
  -selector "docker:label:workload:agente-atendimento"
sleep 5

echo "== buscando SVID, de um container SEPARADO, só com a label certa =="
docker run --rm --name li-demo-workload --network li-demo-spire-net \
  --label workload=agente-atendimento \
  -v spire-agent-socket:/tmp/spire-agent/public:ro \
  --entrypoint /opt/spire/bin/spire-agent \
  ghcr.io/spiffe/spire-agent:1.9.6 \
  api fetch x509 -socketPath /tmp/spire-agent/public/api.sock

echo
echo "== limpando =="
docker rm -f li-demo-spire-server li-demo-spire-agent
docker network rm li-demo-spire-net
docker volume rm spire-agent-socket
