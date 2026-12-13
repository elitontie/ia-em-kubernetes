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
| 4 | SPIFFE/SPIRE resolve o "secret zero" | [`ep04-spiffe-spire-secret-zero/`](./ep04-spiffe-spire-secret-zero) | [LinkedIn](https://www.linkedin.com/pulse/os-epis%C3%B3dios-2-e-3-escondiam-um-segredo-est%C3%A1tico-meio-eliton-lopes-mbvmf) |
| 5 | mTLS/service mesh: a mesma identidade (SVID) também fecha o canal de transporte, não só autentica | [`ep05-mtls-service-mesh/`](./ep05-mtls-service-mesh) | em breve |
| 6 | RBAC de MCP: granularidade por ferramenta (o agente só tem a tool que precisa, não todas) | [`ep06-rbac-mcp/`](./ep06-rbac-mcp) | em breve |
| 7 | Fechamento: volta ao cenário do episódio 1 e mostra o que mudou com as 6 camadas | _ainda não criada_ | pendente |

Tabela mostra o plano completo da temporada 1, mesmo o que ainda não foi
escrito/testado — pra ficar claro onde a série está indo, sem fingir que já
está pronto.

> [!NOTE]
> Até o fechamento da temporada, a ideia é sair dos testes de mecanismo
> isolado (Keycloak sozinho, SPIRE sozinho) e montar o cenário com uma
> aplicação real: os dois agentes (atendimento e faturamento) rodando de
> verdade, conversando via A2A, com MCP, protegidos pelas camadas já
> testadas nos episódios anteriores. Isso deve começar a aparecer a partir
> do episódio 5 (mTLS exige dois serviços reais se autenticando entre si).

## Como rodar

Cada episódio é independente e autocontido — não precisa rodar os anteriores
pra testar um específico. Clone o repositório, entre na pasta do episódio
que quiser, e rode o script de teste:

```bash
git clone https://github.com/elitontie/ia-em-kubernetes.git
cd ia-em-kubernetes/ep03-token-exchange-obo
chmod +x run-test.sh
./run-test.sh
```

Cada `run-test.sh` sobe os containers Docker necessários (Keycloak, SPIRE
etc.), executa o teste exato descrito no artigo correspondente, imprime o
resultado real (token decodificado, SVID emitido, o que for o caso) e **limpa
tudo no final** — não deixa nada rodando pra trás. Pra ver exatamente o que o
script faz antes de rodar, abra o `run-test.sh` da pasta — são poucas
dezenas de linhas, comentadas.

Requisito único: Docker funcionando (`docker info` sem erro). Em alguns
episódios há um aviso específico sobre Docker Desktop vs. Docker Engine
nativo — leia o `README.md` da pasta antes de rodar, se o teste falhar de
forma estranha.

## Requisitos

- Docker (todos os episódios)
- [kind](https://kind.sigs.k8s.io/) (episódio 1 em diante, quando houver cluster Kubernetes de verdade envolvido)

Cada pasta de episódio tem seu próprio `README.md` com os comandos exatos usados no artigo — nada aqui foi inventado, é o registro literal do que foi testado antes de escrever.

## Licença

MIT — use, adapte, reproduza à vontade.
