#!/usr/bin/env python3
"""
Agente de faturamento — servidor HTTPS com mTLS real via SPIRE.

Só aceita conexão se o certificado do cliente:
1. For validado contra o trust bundle do SPIRE (handshake TLS padrão,
   feito pelo próprio módulo ssl — cuida da CRIPTOGRAFIA do canal).
2. Tiver, no SAN (Subject Alternative Name) do certificado, uma URI SPIFFE
   que bate com a identidade esperada do agente de atendimento — isso é a
   AUTORIZAÇÃO de verdade, não só "tem certificado válido de algum lugar".

Os arquivos svid.0.pem / svid.0.key / bundle.0.pem vêm de
`spire-agent api fetch x509 -write <dir>` — não são gerados à mão.
"""
import http.server
import ssl
import sys
from cryptography import x509

SVID_DIR = "/svid"
ALLOWED_SPIFFE_ID = "spiffe://ia-em-kubernetes.local/agente-atendimento"


def spiffe_id_from_peer_cert(der_bytes):
    cert = x509.load_der_x509_certificate(der_bytes)
    san = cert.extensions.get_extension_for_class(x509.SubjectAlternativeName)
    uris = san.value.get_values_for_type(x509.UniformResourceIdentifier)
    return uris[0] if uris else None


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        der = self.connection.getpeercert(binary_form=True)
        caller_spiffe_id = spiffe_id_from_peer_cert(der) if der else None
        print(f"[faturamento] conexão TLS validada, SPIFFE ID do chamador: {caller_spiffe_id}", flush=True)

        if caller_spiffe_id != ALLOWED_SPIFFE_ID:
            self.send_response(403)
            self.end_headers()
            self.wfile.write(
                f"negado: {caller_spiffe_id} nao e o agente de atendimento autorizado\n".encode()
            )
            print(f"[faturamento] REJEITADO: {caller_spiffe_id} != {ALLOWED_SPIFFE_ID}", flush=True)
            return

        self.send_response(200)
        self.end_headers()
        self.wfile.write(
            f"reembolso processado — chamador autenticado como {caller_spiffe_id}\n".encode()
        )
        print(f"[faturamento] ACEITO: requisição processada para {caller_spiffe_id}", flush=True)


def main():
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(certfile=f"{SVID_DIR}/svid.0.pem", keyfile=f"{SVID_DIR}/svid.0.key")
    ctx.load_verify_locations(cafile=f"{SVID_DIR}/bundle.0.pem")
    ctx.verify_mode = ssl.CERT_REQUIRED  # mTLS: exige certificado do cliente

    server = http.server.HTTPServer(("0.0.0.0", 8443), Handler)
    server.socket = ctx.wrap_socket(server.socket, server_side=True)
    print("[faturamento] servidor HTTPS com mTLS escutando em :8443", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
