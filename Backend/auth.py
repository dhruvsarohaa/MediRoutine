"""Firebase sign-in check for a backend reachable from the internet (Cloudflare tunnel).

Off unless FIREBASE_AUTH_PROJECT is set (tools/backend_tunnel.py sets it to the Firebase project id).
When on, every request except GET /health and CORS preflights must carry
`Authorization: Bearer <Firebase ID token>` from that project; the app sends its anonymous-sign-in
token. Tokens are verified with Google's public keys (google-auth), and a verified token is remembered
until it expires so Google's keys are not fetched on every call.
"""

from __future__ import annotations

import asyncio
import os
import time

from fastapi import Request
from fastapi.responses import JSONResponse

FIREBASE_AUTH_PROJECT = os.getenv("FIREBASE_AUTH_PROJECT", "").strip()
OPEN_PATHS = {"/health"}

_verified: dict[str, float] = {}  # token -> expiry (epoch seconds)


def _verify(token: str) -> None:
    now = time.time()
    exp = _verified.get(token)
    if exp and exp > now:
        return
    from google.auth.transport import requests as google_requests
    from google.oauth2 import id_token

    claims = id_token.verify_firebase_token(token, google_requests.Request(), audience=FIREBASE_AUTH_PROJECT)
    if not claims or not claims.get("sub"):
        raise ValueError("no user in token")
    if len(_verified) > 1000:
        _verified.clear()
    _verified[token] = float(claims.get("exp", now + 300))


async def firebase_auth_middleware(request: Request, call_next):
    if (
        not FIREBASE_AUTH_PROJECT
        or request.method == "OPTIONS"
        or request.url.path in OPEN_PATHS
    ):
        return await call_next(request)
    header = request.headers.get("authorization", "")
    if not header.lower().startswith("bearer "):
        return JSONResponse({"detail": "Sign-in required."}, status_code=401)
    try:
        await asyncio.to_thread(_verify, header[7:].strip())
    except Exception:  # noqa: BLE001 - any verification problem is a 401
        return JSONResponse({"detail": "Sign-in not accepted."}, status_code=401)
    return await call_next(request)
