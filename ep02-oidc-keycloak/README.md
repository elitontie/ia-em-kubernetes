# Episódio 2 — OIDC dá identidade real ao agente de faturamento

Reproduz, de forma isolada, o teste usado no [artigo do episódio 2](https://www.linkedin.com/pulse/o-agente-de-faturamento-agora-tem-uma-identidade-verdade-eliton-lopes-3zlnf/).

## O que isso prova

Antes do OIDC, o agente de faturamento só sabia "veio de um agente autenticado" — sem nenhuma prova verificável. Com OIDC, ele recebe um token assinado por um provedor real, com:

- `iss` — emissor real e descobrível (não um segredo compartilhado)
- `sub` — identidade estável do client
- `azp` — nomeia explicitamente quem é (`agente-faturamento`)

Qualquer serviço que confie nesse provedor pode verificar esse token de forma independente.

## Como rodar

```bash
docker compose up -d
bash run-test.sh
docker compose down
```

## Resultado esperado (resumido)

```json
{
  "iss": "http://localhost:8089/realms/li-demo",
  "sub": "<uuid do client>",
  "azp": "agente-faturamento",
  "client_id": "agente-faturamento",
  "aud": "account"
}
```

## O que isso NÃO resolve

Esse token prova a identidade do **agente**, não carrega nenhuma informação sobre **quem pediu** o reembolso originalmente.

> [!WARNING]
> Essa segunda lacuna é fechada no [episódio 3](../ep03-token-exchange-obo) com token exchange.
