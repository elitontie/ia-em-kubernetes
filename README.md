# IA em Kubernetes — laboratório de identidade, segurança e observabilidade

Código e scripts reproduzíveis que acompanham a série de artigos **"IA em Kubernetes"**, sobre limitar o poder de agentes de IA que rodam em produção — identidade, autorização, delegação e observabilidade, tudo testado de verdade, nunca só no discurso.

Cenário fio-condutor de toda a série: um atendente interno pede, via chat, o cancelamento e reembolso de um pedido. Um agente de atendimento inicia o cancelamento (via MCP) e aciona um agente de faturamento (via A2A) para processar o reembolso. A série resolve, episódio por episódio, duas perguntas: **o agente está autorizado a agir?** e **o papel de quem pediu ainda é respeitado no fim da cadeia?**

```mermaid
flowchart LR
    A[Chat interno<br/>Atendente] -->|pedido| B[Agente de<br/>Atendimento]
    B -->|MCP: iniciar<br/>cancelamento| B
    B -->|A2A + token| C[Agente de<br/>Faturamento]
    C -->|executa| D[Reembolso]

    classDef resolved fill:#064e3b,stroke:#34d399,color:#e2e8f0
    classDef open fill:#881337,stroke:#fb7185,color:#fecdd3
    class B,C resolved
    class D open
```

> [!NOTE]
> Tudo aqui roda 100% em ferramentas open source, local, via Docker — sem nenhuma dependência de nuvem ou de distribuição proprietária. Cada script foi executado de verdade antes de qualquer artigo ser escrito; nada aqui é hipotético.

## Episódios

| Episódio | Tema | Pasta | Artigo |
|---|---|---|---|
| 1 | O problema: chat, MCP, A2A, duas perguntas sem resposta | [`ep01-identidade-sa-kubernetes/`](./ep01-identidade-sa-kubernetes) | [LinkedIn](https://www.linkedin.com/pulse/um-atendente-pediu-reembolso-em-nome-do-cliente-dois-agentes-lopes-gy7pf/) |
| 2 | OIDC dá identidade real ao agente de faturamento | [`ep02-oidc-keycloak/`](./ep02-oidc-keycloak) | [LinkedIn](https://www.linkedin.com/pulse/o-agente-de-faturamento-agora-tem-uma-identidade-verdade-eliton-lopes-3zlnf/) |
| 3 | Token exchange / On-Behalf-Of fecha a segunda pergunta | [`ep03-token-exchange-obo/`](./ep03-token-exchange-obo) | [LinkedIn](https://www.linkedin.com/pulse/cadeia-agora-sabe-quem-pediu-o-reembolso-falta-algu%C3%A9m-eliton-lopes-mpoaf/) |
| 4 | SPIFFE/SPIRE resolve o "secret zero" | [`ep04-spiffe-spire-secret-zero/`](./ep04-spiffe-spire-secret-zero) | em breve |

Próximos episódios (mTLS/service mesh, RBAC de MCP, fechamento) serão adicionados aqui conforme publicados.

## Requisitos

- Docker (todos os episódios)
- [kind](https://kind.sigs.k8s.io/) (episódio 1 em diante, quando houver cluster Kubernetes de verdade envolvido)

Cada pasta de episódio tem seu próprio `README.md` com os comandos exatos usados no artigo — nada aqui foi inventado, é o registro literal do que foi testado antes de escrever.

## Licença

MIT — use, adapte, reproduza à vontade.
