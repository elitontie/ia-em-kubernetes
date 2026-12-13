# Episódio 6 — RBAC de MCP

Companion code do [episódio 6 da série "IA em Kubernetes"](../README.md):
um **MCP server real** (protocolo de verdade — sessão, `ListTools`,
`CallTool` via streamable HTTP) expõe 3 ferramentas, cada uma restrita a um
papel específico. Padrão *maker-checker*: quem propõe o reembolso nunca é
quem aprova.

## O que este teste prova

Três ferramentas, três papéis, RBAC puro (papel tem ou não tem a permissão —
sem nenhum valor em R$ ou regra condicional/ABAC envolvida):

| Ferramenta | Papel permitido |
|---|---|
| `iniciar_cancelamento` | `agente-atendimento` |
| `iniciar_reembolso` (propõe, não aprova) | `agente-faturamento` |
| `aprovar_reembolso` | `supervisor` |

O papel do chamador chega via header HTTP (`X-Caller-Role`) — simula, de
forma simplificada, uma identidade já verificada por uma camada anterior
(OIDC/SPIFFE dos episódios 2-5). O servidor nunca confia em nada que o
cliente diga sobre si mesmo além desse papel já resolvido.

Rodando os 4 clientes (3 papéis legítimos + 1 papel desconhecido), cada um
só consegue a ferramenta que lhe pertence — as outras duas são negadas pela
aplicação, não pelo transporte.

## Como rodar

```bash
chmod +x run-test.sh
./run-test.sh
```

Único requisito: Docker (nenhuma pegadinha de Docker Desktop vs WSL aqui —
esse teste não depende de atestação cross-container, só de HTTP comum).

## Arquivos

- `mcp-server/server.py` — MCP server real (biblioteca oficial `mcp`, API
  `FastMCP`), com um middleware ASGI simples extraindo o papel do header e
  cada ferramenta checando esse papel antes de executar.
- `mcp-server/client.py` — cliente MCP real (mesma biblioteca), conecta
  como um papel específico e tenta as 3 ferramentas, imprimindo o resultado.
- `run-test.sh` — sobe o server, roda os 4 clientes em sequência, limpa tudo.

## Nota técnica

A proteção de DNS rebinding do SDK do MCP por padrão só aceita requisições
com `Host: localhost` — rodando em containers Docker com nome de rede
próprio, é preciso declarar esse host explicitamente em
`TransportSecuritySettings(allowed_hosts=[...])` no servidor (ver comentário
em `server.py`). Isso não foi desligado, foi configurado corretamente —
é uma proteção real que vale a pena entender, não só silenciar.
