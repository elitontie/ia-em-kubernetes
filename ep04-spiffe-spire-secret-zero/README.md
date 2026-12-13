# Episódio 4 — SPIFFE/SPIRE resolve o "secret zero"

Companion code do [episódio 4 da série "IA em Kubernetes"](../README.md)
no LinkedIn: como um agente prova sua identidade sem carregar nenhum
segredo estático (`client_secret`) configurado manualmente.

## O que este teste prova

Um SPIRE Server + Agent isolados emitem um certificado real (SVID/X.509)
para um workload **identificado só por uma característica observável do
seu ambiente** (aqui: a label `workload=agente-atendimento` do container
Docker) — sem nenhuma senha compartilhada entre quem pede a identidade e
quem a concede.

> [!WARNING]
> **Windows + Docker Desktop:** a atestação cross-container (workload e
> agent em containers separados) não funciona de forma confiável no motor
> do Docker Desktop. Rode isto num Docker Engine nativo — por exemplo numa
> distro WSL2 com `docker-ce` instalado diretamente (não a integração WSL
> do Docker Desktop). Confirme com `docker info | grep "Operating System"`:
> se aparecer "Docker Desktop (containerized)", ainda é o motor errado.
> Detalhes da causa raiz real (não é bug do SO, é o "legacy container
> locator" do attestor `docker`) estão no artigo e nos comentários do
> `agent.conf` desta pasta.

## Como rodar

```bash
chmod +x run-test.sh
./run-test.sh
```

O script sobe o SPIRE Server e Agent via Docker, gera um join token, registra
a regra de atestação (`docker:label:workload:agente-atendimento`), sobe um
**container separado** com essa label, e busca o SVID. No final, limpa tudo.

## Saída esperada

```
Received 1 svid after ~4ms

SPIFFE ID:              spiffe://ia-em-kubernetes.local/agente-atendimento
SVID Valid After:       ...
SVID Valid Until:       ...
```

## Arquivos

- `server-conf/server.conf` — configuração do SPIRE Server (SQL/sqlite
  como datastore, join_token como node attestor).
- `agent-conf/agent.conf` — configuração do SPIRE Agent (`WorkloadAttestor
  "docker"` com `use_new_container_locator = true` — ver aviso acima).
- `run-test.sh` — orquestra todo o ciclo de vida do teste, do zero até a
  limpeza final.
