#!/usr/bin/env python3
"""MCP server com RBAC real por ferramenta: cada tool só aceita um papel."""
import contextvars
from mcp.server.fastmcp import FastMCP
from mcp.server.transport_security import TransportSecuritySettings

CALLER_ROLE = contextvars.ContextVar("caller_role", default=None)

mcp = FastMCP(
    "faturamento-rbac-demo",
    transport_security=TransportSecuritySettings(
        # Proteção de DNS rebinding do MCP SDK por padrão só aceita Host
        # "localhost" — aqui o cliente chama pelo nome do container na rede
        # Docker isolada do teste, então precisa declarar esse host.
        allowed_hosts=["li-demo-mcp-server:8765", "localhost:8765"],
        allowed_origins=["*"],
    ),
)

ALLOWED = {
    "iniciar_cancelamento": {"agente-atendimento"},
    "iniciar_reembolso": {"agente-faturamento"},
    "aprovar_reembolso": {"supervisor"},
}


def check_role(tool_name: str) -> None:
    role = CALLER_ROLE.get()
    allowed = ALLOWED[tool_name]
    if role not in allowed:
        raise PermissionError(
            f"RBAC: papel '{role}' nao tem a ferramenta '{tool_name}' (permitido: {allowed})"
        )


@mcp.tool()
def iniciar_cancelamento(pedido_id: str) -> str:
    """Inicia o cancelamento de um pedido."""
    check_role("iniciar_cancelamento")
    return f"cancelamento iniciado para o pedido {pedido_id}"


@mcp.tool()
def iniciar_reembolso(pedido_id: str) -> str:
    """Propoe um reembolso (nao aprova)."""
    check_role("iniciar_reembolso")
    return f"reembolso PROPOSTO para o pedido {pedido_id} — aguardando aprovacao de um supervisor"


@mcp.tool()
def aprovar_reembolso(pedido_id: str) -> str:
    """Aprova um reembolso ja proposto. So o papel supervisor tem essa ferramenta."""
    check_role("aprovar_reembolso")
    return f"reembolso do pedido {pedido_id} APROVADO"


class RoleMiddleware:
    """Extrai o header X-Caller-Role e expoe via contextvar pros tools lerem."""

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] == "http":
            headers = dict(scope.get("headers", []))
            raw = headers.get(b"x-caller-role")
            role = raw.decode() if raw else None
            token = CALLER_ROLE.set(role)
            try:
                await self.app(scope, receive, send)
            finally:
                CALLER_ROLE.reset(token)
        else:
            await self.app(scope, receive, send)


app = RoleMiddleware(mcp.streamable_http_app())

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8765)
