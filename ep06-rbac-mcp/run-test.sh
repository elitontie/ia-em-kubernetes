#!/usr/bin/env bash
# Episódio 6 — RBAC de MCP: cada ferramenta só aceita um papel específico.
#
# MCP server REAL (protocolo de verdade: sessão, ListTools, CallTool via
# streamable HTTP — não é uma função Python comum chamada direto) expõe 3
# ferramentas. Cada uma só aceita UM papel, verificado a partir de um header
# (simula o papel que, numa topologia real, viria de uma identidade já
# verificada — OIDC/SPIFFE dos episódios anteriores).
#
# Padrão "maker-checker": quem propõe o reembolso nunca é quem aprova —
# isso é RBAC puro (papel tem ou não tem a permissão), sem nenhum valor em
# R$ ou regra condicional (ABAC) envolvida.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMG=python:3.12-slim
PIP_INSTALL="pip install --quiet --no-input 'mcp<2' uvicorn"

echo "== limpando ambiente anterior =="
docker rm -f li-demo-mcp-server 2>/dev/null || true
docker network rm li-demo-rbac-net 2>/dev/null || true
docker network create li-demo-rbac-net

echo "== subindo o MCP server (RBAC por ferramenta) =="
docker run -d --name li-demo-mcp-server --network li-demo-rbac-net \
  -v "$SCRIPT_DIR/mcp-server:/app" -w /app \
  "$IMG" sh -c "$PIP_INSTALL && python server.py"
sleep 4
docker logs li-demo-mcp-server 2>&1 | tail -4

run_client () {
  local role="$1"
  echo
  echo "== cliente conectando como papel: $role =="
  docker run --rm --network li-demo-rbac-net \
    -v "$SCRIPT_DIR/mcp-server:/app" -w /app \
    -e MCP_SERVER_URL="http://li-demo-mcp-server:8765/mcp" \
    "$IMG" sh -c "$PIP_INSTALL -q && python client.py $role http://li-demo-mcp-server:8765/mcp"
}

run_client agente-atendimento
run_client agente-faturamento
run_client supervisor
run_client qualquer-um

echo
echo "== limpando =="
docker rm -f li-demo-mcp-server
docker network rm li-demo-rbac-net
