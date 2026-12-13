# Episódio 5 — mTLS/service mesh

Companion code do [episódio 5 da série "IA em Kubernetes"](../README.md):
a mesma identidade (SVID) emitida no episódio 4 também fecha o **canal de
transporte** entre dois serviços reais — não só prova identidade, criptografa
e autentica a conexão nos dois sentidos.

## O que este teste prova

Dois serviços HTTPS mínimos, em containers separados, trocando dados com
**mTLS real** (certificado de cliente E servidor, ambos emitidos pelo SPIRE
do episódio 4 — nada autoassinado à mão):

1. **Teste 1 — chamador autorizado:** o "agente de atendimento" chama o
   "agente de faturamento" apresentando seu certificado SPIRE. Handshake TLS
   valida os dois lados; o servidor também confere a identidade (SPIFFE ID)
   extraída do certificado do cliente antes de responder. Resultado: `200`.
2. **Teste 2 — chamador com identidade válida, mas não autorizado:** um
   terceiro serviço, "agente de relatórios", TAMBÉM tem um certificado SPIRE
   legítimo (emitido pelo mesmo trust domain) — o handshake mTLS funciona
   normalmente. Mas o servidor rejeita com `403`, porque o SPIFFE ID dele
   não está na lista de quem pode chamar essa rota.

**A lição do teste 2 é o ponto central do episódio:** mTLS prova que alguém
pertence ao seu domínio de confiança. Isso não é a mesma coisa que provar
que essa pessoa específica pode fazer essa ação específica — essa segunda
checagem é responsabilidade da aplicação, não do canal de transporte (gancho
pro episódio 6, RBAC de MCP).

## Como rodar

```bash
chmod +x run-test.sh
./run-test.sh
```

Mesmo requisito do episódio 4: Docker Engine nativo (WSL2 com `docker-ce`,
não a integração do Docker Desktop) — necessário pra atestação cross-container
funcionar. Ver aviso no `README.md` do episódio 4 se tiver dúvida.

## Arquivos

- `server-conf/`, `agent-conf/` — mesma configuração do SPIRE do episódio 4
  (reaproveitada, com 3 identidades registradas desta vez).
- `services/faturamento_server.py` — servidor HTTPS com mTLS (Python stdlib
  `ssl` + `cryptography` só pra ler o SPIFFE ID do certificado do cliente).
- `services/atendimento_client.py` — cliente HTTPS com certificado próprio;
  usado também pelo "agente de relatórios" no teste 2 (mesmo script, SVID
  diferente montado no container).
- `run-test.sh` — orquestra os dois testes (positivo e negativo) e limpa tudo
  no final.
