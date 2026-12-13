#!/usr/bin/env python3
"""
Agente de atendimento — cliente HTTPS que se conecta ao agente de
faturamento apresentando seu próprio certificado SPIRE (mTLS real).

Também valida a identidade do SERVIDOR (não só confia porque "o TLS
fechou") — imprime o SPIFFE ID do servidor extraído do certificado dele,
pra deixar claro que a validação é nos dois sentidos.
"""
import http.client
import ssl
import sys
from cryptography import x509

SVID_DIR = "/svid"
EXPECTED_SERVER_SPIFFE_ID = "spiffe://ia-em-kubernetes.local/agente-faturamento"


def spiffe_id_from_peer_cert(der_bytes):
    cert = x509.load_der_x509_certificate(der_bytes)
    san = cert.extensions.get_extension_for_class(x509.SubjectAlternativeName)
    uris = san.value.get_values_for_type(x509.UniformResourceIdentifier)
    return uris[0] if uris else None


def main():
    host = sys.argv[1] if len(sys.argv) > 1 else "li-demo-faturamento"

    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ctx.check_hostname = False  # validamos a identidade via SPIFFE ID, não hostname
    ctx.load_cert_chain(certfile=f"{SVID_DIR}/svid.0.pem", keyfile=f"{SVID_DIR}/svid.0.key")
    ctx.load_verify_locations(cafile=f"{SVID_DIR}/bundle.0.pem")
    ctx.verify_mode = ssl.CERT_REQUIRED

    conn = http.client.HTTPSConnection(host, 8443, context=ctx, timeout=10)
    conn.connect()

    server_der = conn.sock.getpeercert(binary_form=True)
    server_spiffe_id = spiffe_id_from_peer_cert(server_der)
    print(f"[atendimento] canal TLS estabelecido. servidor se identificou como: {server_spiffe_id}", flush=True)
    if server_spiffe_id != EXPECTED_SERVER_SPIFFE_ID:
        print(f"[atendimento] ALERTA: servidor nao e quem eu esperava ({EXPECTED_SERVER_SPIFFE_ID})", flush=True)
        sys.exit(1)

    conn.request("GET", "/reembolso")
    resp = conn.getresponse()
    body = resp.read().decode()
    print(f"[atendimento] resposta do servidor: HTTP {resp.status} — {body.strip()}", flush=True)


if __name__ == "__main__":
    main()
