#!/usr/bin/env python3
"""Cliente MCP real: conecta no server, se identifica com um papel via
header, e tenta chamar as 3 ferramentas — mostra o que cada papel consegue
e o que é negado por RBAC."""
import asyncio
import sys
from mcp import ClientSession
from mcp.client.streamable_http import streamablehttp_client

async def try_tool(session: ClientSession, tool_name: str, **kwargs):
    try:
        result = await session.call_tool(tool_name, kwargs)
        if result.isError:
            text = result.content[0].text if result.content else "erro sem detalhe"
            print(f"  [{tool_name}] NEGADO -> {text}")
        else:
            text = result.content[0].text if result.content else "(sem retorno)"
            print(f"  [{tool_name}] OK -> {text}")
    except Exception as e:
        print(f"  [{tool_name}] ERRO DE TRANSPORTE -> {e}")


async def main():
    role = sys.argv[1] if len(sys.argv) > 1 else "agente-atendimento"
    url = sys.argv[2] if len(sys.argv) > 2 else "http://localhost:8765/mcp"
    print(f"== conectando como papel: {role} ==")
    async with streamablehttp_client(url, headers={"X-Caller-Role": role}) as (read, write, _):
        async with ClientSession(read, write) as session:
            await session.initialize()
            await try_tool(session, "iniciar_cancelamento", pedido_id="pedido-123")
            await try_tool(session, "iniciar_reembolso", pedido_id="pedido-123")
            await try_tool(session, "aprovar_reembolso", pedido_id="pedido-123")


if __name__ == "__main__":
    asyncio.run(main())
