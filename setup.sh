#!/bin/bash
# ============================================================
# A2IT Showroom — Setup completo
# Ubuntu 24.04 LTS
# Correr como: bash setup.sh
# ============================================================
set -e

echo "=================================================="
echo " A2IT Showroom — Setup"
echo "=================================================="

# --- 1. Sistema ---
echo "[1/6] A actualizar sistema..."
sudo apt-get update -qq
sudo apt-get upgrade -y -qq
sudo apt-get install -y -qq \
    python3.12 python3.12-venv python3-pip \
    nginx git curl wget unzip \
    certbot python3-certbot-nginx \
    ufw

# --- 2. Estrutura de pastas ---
echo "[2/6] A criar estrutura de pastas..."
sudo mkdir -p /opt/a2it-showroom/{api,web,demos,templates,logs}
sudo chown -R fcouto:fcouto /opt/a2it-showroom

# --- 3. Python venv + FastAPI ---
echo "[3/6] A instalar Python dependencies..."
cd /opt/a2it-showroom/api
python3.12 -m venv venv
source venv/bin/activate
pip install -q fastapi uvicorn[standard] httpx python-multipart pyyaml python-jose[cryptography] aiofiles

# --- 4. Clonar demo EPAL do GitHub ---
echo "[4/6] A fazer deploy da demo EPAL..."
cd /opt/a2it-showroom/web
if [ -d "epal_demo" ]; then
    cd epal_demo && git pull
else
    git clone https://github.com/fcouto-maker/epal_demo.git
fi
# Copiar ficheiros da demo para a pasta web raiz
cp -r /opt/a2it-showroom/web/epal_demo/github_pages/* /opt/a2it-showroom/web/

# --- 5. API proxy para IBM Orchestrate ---
echo "[5/6] A criar API proxy..."
cat > /opt/a2it-showroom/api/main.py << 'PYEOF'
#!/usr/bin/env python3
"""
A2IT Showroom — API Proxy para IBM watsonx Orchestrate
"""
import os
import asyncio
import time
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from typing import Optional
import httpx

app = FastAPI(title="A2IT Showroom API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

WXO_URL    = "https://api.eu-de.watson-orchestrate.cloud.ibm.com/instances/39b5348f-fa46-4018-9506-957a31916cb1"
AGENT_ID   = "ae8e1055-a7ff-4ad3-a8b8-10d8cd5ae561"
IBM_APIKEY = os.getenv("IBM_API_KEY", "")

_token_cache = {"token": None, "expiry": 0}

async def get_token():
    now = time.time()
    if _token_cache["token"] and _token_cache["expiry"] - now > 60:
        return _token_cache["token"]
    async with httpx.AsyncClient() as client:
        r = await client.post(
            "https://iam.cloud.ibm.com/identity/token",
            data={"grant_type": "urn:ibm:params:oauth:grant-type:apikey", "apikey": IBM_APIKEY},
            headers={"Content-Type": "application/x-www-form-urlencoded"},
            timeout=15
        )
        r.raise_for_status()
        data = r.json()
        _token_cache["token"] = data["access_token"]
        _token_cache["expiry"] = now + data.get("expires_in", 3600)
    return _token_cache["token"]

class ChatRequest(BaseModel):
    message: str
    thread_id: Optional[str] = None

@app.post("/api/chat")
async def chat(req: ChatRequest):
    token = await get_token()
    headers = {"Authorization": f"Bearer {token}", "Content-Type": "application/json"}
    body = {
        "message": {"role": "user", "content": req.message},
        "agent_id": AGENT_ID
    }
    if req.thread_id:
        body["thread_id"] = req.thread_id

    async with httpx.AsyncClient(timeout=90) as client:
        # Criar run
        r = await client.post(f"{WXO_URL}/v1/orchestrate/runs", headers=headers, json=body)
        r.raise_for_status()
        run = r.json()
        run_id = run["run_id"]
        thread_id = run["thread_id"]

        # Polling (max 60 seg)
        for _ in range(40):
            await asyncio.sleep(1.5)
            r = await client.get(f"{WXO_URL}/v1/orchestrate/runs/{run_id}", headers=headers)
            r.raise_for_status()
            status = r.json().get("status", "").lower()
            if status in ("completed", "failed", "cancelled"):
                break

        # Buscar mensagens
        r = await client.get(f"{WXO_URL}/v1/orchestrate/threads/{thread_id}/messages", headers=headers)
        r.raise_for_status()
        msgs = r.json()

    # msgs pode ser array directo ou objecto com chave
    all_msgs = msgs if isinstance(msgs, list) else msgs.get("messages", msgs.get("data", []))
    assistant_msgs = sorted(
        [m for m in all_msgs if m.get("role") == "assistant"],
        key=lambda m: m.get("created_on", ""),
        reverse=True
    )
    reply = ""
    if assistant_msgs:
        content = assistant_msgs[0].get("content", [])
        if isinstance(content, str):
            reply = content
        elif isinstance(content, list):
            reply = " ".join(
                c.get("text", "") for c in content
                if c.get("response_type") == "text" or c.get("type") == "text"
            )

    return {"reply": reply or "(sem resposta)", "thread_id": thread_id}

@app.get("/api/health")
async def health():
    return {"status": "ok", "service": "A2IT Showroom"}
PYEOF

# --- 6. Systemd service ---
echo "[6/6] A configurar serviços..."

# API service
sudo tee /etc/systemd/system/a2it-showroom-api.service > /dev/null << 'SVCEOF'
[Unit]
Description=A2IT Showroom API
After=network.target

[Service]
User=fcouto
WorkingDirectory=/opt/a2it-showroom/api
Environment="IBM_API_KEY=PLACEHOLDER_IBM_API_KEY"
ExecStart=/opt/a2it-showroom/api/venv/bin/uvicorn main:app --host 127.0.0.1 --port 8000
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
SVCEOF

# nginx config
sudo tee /etc/nginx/sites-available/showroom > /dev/null << 'NGXEOF'
server {
    listen 80;
    server_name showroom.a2it.pt 172.16.90.35;

    # API proxy
    location /api/ {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_read_timeout 90s;
    }

    # Ficheiros estáticos (demos)
    location / {
        root /opt/a2it-showroom/web;
        index index.html;
        try_files $uri $uri/ /index.html;
    }
}
NGXEOF

sudo ln -sf /etc/nginx/sites-available/showroom /etc/nginx/sites-enabled/showroom
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t && sudo systemctl reload nginx

# Firewall
sudo ufw allow ssh
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw --force enable

echo ""
echo "=================================================="
echo " Setup concluído!"
echo "=================================================="
echo ""
echo " Próximo passo — definir a API key IBM:"
echo "   sudo sed -i 's/PLACEHOLDER_IBM_API_KEY/mpgp6Fsuxb3Fqog5iyVebyNYgOI8zMKrbHKnjGYscU8U/' /etc/systemd/system/a2it-showroom-api.service"
echo "   sudo systemctl daemon-reload"
echo "   sudo systemctl enable --now a2it-showroom-api"
echo ""
echo " Testar: curl http://172.16.90.35/api/health"
echo ""
echo " Quando o DNS showroom.a2it.pt estiver configurado:"
echo "   sudo certbot --nginx -d showroom.a2it.pt"
echo "=================================================="
