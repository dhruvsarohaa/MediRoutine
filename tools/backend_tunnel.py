"""Run the MediRoutine backend on this laptop and make it reachable from the family's phones anywhere.

    python tools/backend_tunnel.py --code WZE7M9LP      (first time: the family code from the app)
    python tools/backend_tunnel.py --code WZE7M9LP,T77K6GN4   (several families, comma separated)
    python tools/backend_tunnel.py                      (later runs remember the codes)

What it does:
1. Starts the backend (Backend/server.py) on http://127.0.0.1:8000 with Firebase login checks on.
2. Starts a Cloudflare quick tunnel (no Cloudflare account) and reads its https://....trycloudflare.com
   address. The address changes every run.
3. Signs in to Firebase anonymously as "this laptop", joins the family with the code, and writes the
   address to families/{code}/config/backend. Both phones listen to that document and switch to the
   new address on their own.

Run it with the backend's Python (the one that has Backend/requirements.txt installed), e.g.
    %LOCALAPPDATA%\\MediRoutine\\venv\\Scripts\\python.exe tools\\backend_tunnel.py
Firebase key: set FIREBASE_LAPTOP_API_KEY in Backend/.env to a key restricted to the
Firebase APIs (the app's own key is restricted to the Android app and is used only as a fallback).
Stop with Ctrl+C. Nothing secret is printed. The laptop's Firebase sign-in is kept in
%LOCALAPPDATA%\\MediRoutine\\tunnel.json (outside the repository).
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BACKEND = ROOT / "Backend"
GOOGLE_SERVICES = ROOT / "flutter_app" / "android" / "app" / "google-services.json"
STATE = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "MediRoutine" / "tunnel.json"
TUNNEL_RE = re.compile(r"https://[a-z0-9-]+\.trycloudflare\.com")


def env_value(name: str) -> str | None:
    """`name` from the environment or Backend/.env (git-ignored), without printing it."""
    if os.environ.get(name):
        return os.environ[name].strip()
    try:
        for line in (BACKEND / ".env").read_text(encoding="utf-8").splitlines():
            key, sep, value = line.partition("=")
            if sep and key.strip() == name:
                return value.strip().strip("\"'") or None
    except OSError:
        pass
    return None


def firebase_config() -> tuple[str, str]:
    """(API key, project id). The app's key is restricted to the Android app, so the laptop uses its own
    key from FIREBASE_LAPTOP_API_KEY when set, and falls back to the app's key otherwise."""
    g = json.loads(GOOGLE_SERVICES.read_text(encoding="utf-8"))
    app_key = g["client"][0]["api_key"][0]["current_key"]
    return env_value("FIREBASE_LAPTOP_API_KEY") or app_key, g["project_info"]["project_id"]


def http_json(method: str, url: str, body: dict | None = None, token: str | None = None, form: bool = False) -> dict:
    data = None
    headers = {}
    if body is not None:
        if form:
            data = urllib.parse.urlencode(body).encode()
            headers["Content-Type"] = "application/x-www-form-urlencoded"
        else:
            data = json.dumps(body).encode()
            headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")[:300]
        raise RuntimeError(f"{method} {url.split('?')[0]} -> HTTP {e.code}: {detail}") from None


def load_state() -> dict:
    try:
        return json.loads(STATE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def save_state(state: dict) -> None:
    STATE.parent.mkdir(parents=True, exist_ok=True)
    STATE.write_text(json.dumps(state), encoding="utf-8")


def sign_in(api_key: str, state: dict) -> tuple[str, str]:
    """Anonymous Firebase user for this laptop, kept between runs. Returns (id_token, uid)."""
    if state.get("refresh_token"):
        try:
            d = http_json(
                "POST",
                f"https://securetoken.googleapis.com/v1/token?key={api_key}",
                {"grant_type": "refresh_token", "refresh_token": state["refresh_token"]},
                form=True,
            )
            state["refresh_token"] = d["refresh_token"]
            save_state(state)
            return d["id_token"], d["user_id"]
        except RuntimeError:
            pass  # expired: make a new one below
    d = http_json("POST", f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={api_key}", {"returnSecureToken": True})
    state["refresh_token"] = d["refreshToken"]
    save_state(state)
    return d["idToken"], d["localId"]


def publish(project: str, code: str, token: str, uid: str, url: str) -> None:
    root = f"projects/{project}/databases/(default)/documents"
    api = f"https://firestore.googleapis.com/v1/{root}"
    # Join the family (the rules let a signed-in user add only themself), then write the address.
    http_json(
        "POST",
        f"{api}:commit",
        {
            "writes": [
                {
                    "transform": {
                        "document": f"{root}/families/{code}",
                        "fieldTransforms": [
                            {"fieldPath": "members", "appendMissingElements": {"values": [{"stringValue": uid}]}}
                        ],
                    },
                    "currentDocument": {"exists": True},
                }
            ]
        },
        token,
    )
    http_json(
        "PATCH",
        f"{api}/families/{code}/config/backend",
        {
            "fields": {
                "url": {"stringValue": url},
                "updatedAt": {"timestampValue": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())},
            }
        },
        token,
    )


def find_cloudflared() -> str:
    for candidate in (
        shutil.which("cloudflared"),
        r"C:\Program Files (x86)\cloudflared\cloudflared.exe",
        r"C:\Program Files\cloudflared\cloudflared.exe",
    ):
        if candidate and Path(candidate).exists():
            return candidate
    sys.exit("cloudflared not found. Install it with: winget install --id Cloudflare.cloudflared -e")


def wait_healthy(port: int, seconds: int = 120) -> None:
    deadline = time.time() + seconds
    while time.time() < deadline:
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=3) as r:
                if r.status == 200:
                    return
        except OSError:
            pass
        time.sleep(1)
    raise RuntimeError("backend did not answer /health in time")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument(
        "--code",
        help="family code(s) shown in the app (ABCD-EFGH, comma separated for several families); remembered for later runs",
    )
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--no-backend", action="store_true", help="the backend is already running on --port")
    args = parser.parse_args()

    state = load_state()
    raw = args.code or ",".join(state.get("codes") or [state.get("code") or ""])
    codes = [c.upper().replace("-", "").strip() for c in raw.split(",") if c.strip()]
    if not codes or any(len(c) != 8 for c in codes):
        sys.exit("Give the family code once: --code ABCD-EFGH (Family tab -> Family sync in the app).")
    state["codes"] = codes
    state.pop("code", None)
    save_state(state)
    api_key, project = firebase_config()

    procs: list[subprocess.Popen] = []

    def stop(*_):
        for p in procs:
            if p.poll() is None:
                p.terminate()
        sys.exit(0)

    signal.signal(signal.SIGINT, stop)

    if not args.no_backend:
        env = dict(os.environ)
        env.setdefault("KUZU_PATH", str(Path(os.environ.get("LOCALAPPDATA", ".")) / "MediRoutine" / "data" / "real.kuzu"))
        # Only signed-in users of this Firebase project may call the backend (Backend/server.py).
        env["FIREBASE_AUTH_PROJECT"] = project
        print(f"Starting backend on http://127.0.0.1:{args.port} ...")
        procs.append(
            subprocess.Popen(
                [sys.executable, "-m", "uvicorn", "server:app", "--host", "127.0.0.1", "--port", str(args.port)],
                cwd=BACKEND,
                env=env,
            )
        )
    wait_healthy(args.port)
    print("Backend is up.")

    tunnel = subprocess.Popen(
        [find_cloudflared(), "tunnel", "--no-autoupdate", "--url", f"http://127.0.0.1:{args.port}"],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",
    )
    procs.append(tunnel)
    url = None
    deadline = time.time() + 90
    assert tunnel.stdout is not None
    for line in tunnel.stdout:
        m = TUNNEL_RE.search(line)
        if m:
            url = m.group(0)
            break
        if time.time() > deadline:
            break
    if not url:
        stop()
        sys.exit("Cloudflare tunnel did not start (check this laptop's internet).")
    # keep draining cloudflared's output so it never blocks
    threading.Thread(target=lambda: [None for _ in tunnel.stdout], daemon=True).start()
    print(f"Tunnel: {url}")

    # The tunnel needs a few seconds before it answers from the internet.
    for _ in range(30):
        try:
            with urllib.request.urlopen(url + "/health", timeout=5) as r:
                if r.status == 200:
                    break
        except OSError:
            time.sleep(2)

    token, uid = sign_in(api_key, state)
    for code in codes:
        try:
            publish(project, code, token, uid, url)
            print(f"Published to family {code[:4]}-{code[4:]}. Phones switch to it automatically (open the app).")
        except RuntimeError as e:
            print(f"Could not publish to family {code[:4]}-{code[4:]}: {e}")
    print("Keep this window open. Ctrl+C to stop.")

    while True:
        time.sleep(5)
        for p in procs:
            if p.poll() is not None:
                print("A process stopped; shutting down.")
                stop()


if __name__ == "__main__":
    main()
