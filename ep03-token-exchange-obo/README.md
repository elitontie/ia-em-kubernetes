# Episódio 3 — Token exchange fecha a segunda pergunta (OBO)

Reproduz, de forma isolada, o teste usado no [artigo do episódio 3](https://www.linkedin.com/pulse/cadeia-agora-sabe-quem-pediu-o-reembolso-falta-algu%C3%A9m-eliton-lopes-mpoaf/).

## O que isso prova

Token exchange ([RFC 8693](https://datatracker.ietf.org/doc/html/rfc8693)) permite trocar um token por outro — mudando a audiência, mas preservando quem era o dono original dele. É o mecanismo por trás de "On-Behalf-Of" (OBO).

No cenário da série: o `agente-atendimento` recebe um token do `atendente-joao` (papel `atendente-nivel-1`) e troca esse token por um novo, com audiência `agente-faturamento` — sem perder a identidade original.

```mermaid
sequenceDiagram
    participant Atendente as atendente-joao
    participant Atendimento as agente-atendimento
    participant Faturamento as agente-faturamento

    Atendente->>Atendimento: login (ROPC)
    Atendimento-->>Atendimento: token: sub=joao, role=atendente-nivel-1, aud=account
    Atendimento->>Atendimento: token exchange (RFC 8693)
    Atendimento-->>Faturamento: token: sub=joao, role=atendente-nivel-1, aud=agente-faturamento
```

## Requisito extra em relação ao episódio 2

Precisa de **duas** feature flags no Keycloak (uma a mais que o episódio 2):

- `token-exchange:v1` — habilita o grant type de troca
- `admin-fine-grained-authz:v1` — habilita a permissão client-to-client (quem pode trocar token pra audiência de quem)

Sem a segunda, a troca falha com 403 mesmo com a primeira habilitada — já está configurada no `docker-compose.yml` deste diretório.

## Como rodar

```bash
docker compose up -d
bash run-test.sh
docker compose down
```

## Resultado esperado (resumido)

**Antes da troca:**
```json
{ "sub": "<uuid>", "azp": "agente-atendimento", "aud": "account",
  "realm_access": { "roles": ["atendente-nivel-1"] } }
```

**Depois da troca (audience=agente-faturamento):**
```json
{ "sub": "<mesmo uuid>", "azp": "agente-atendimento",
  "aud": ["account", "agente-faturamento"],
  "realm_access": { "roles": ["atendente-nivel-1"] } }
```

`sub` e `role` preservados — só a audiência muda.

> [!WARNING]
> Token exchange **entrega a informação**, não decide nada por conta própria. Checar se `atendente-nivel-1` tinha permissão pra aprovar o reembolso ainda é responsabilidade de quem implementa o agente de faturamento. Informação disponível ≠ informação verificada.
