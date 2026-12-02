# EPAL Demo — Publicar no GitHub Pages

Seguir estes passos **uma única vez**. Demora menos de 5 minutos.

---

## Passo 1 — Criar o repositório no GitHub

1. Ir a **github.com** e fazer login (ou criar conta gratuita)
2. Clicar no **+** (canto superior direito) → **New repository**
3. Preencher:
   - **Repository name:** `epal-demo`
   - **Visibility:** ✅ **Public** (obrigatório para GitHub Pages gratuito)
   - Deixar tudo o resto em branco
4. Clicar em **Create repository**

---

## Passo 2 — Fazer upload do ficheiro

1. No repositório recém-criado, clicar em **uploading an existing file** (link no centro da página)
2. Arrastar o ficheiro **`index.html`** (da pasta `epal_demo\`) para a área de upload
3. Em baixo, em **Commit changes**, escrever: `Demo EPAL`
4. Clicar em **Commit changes**

---

## Passo 3 — Activar GitHub Pages

1. No repositório, clicar em **Settings** (separador no topo)
2. No menu lateral esquerdo, clicar em **Pages**
3. Em **Source**, seleccionar **Deploy from a branch**
4. Em **Branch**, seleccionar **main** e a pasta **/ (root)**
5. Clicar em **Save**

---

## Passo 4 — Obter o URL

Após ~1-2 minutos, a página fica disponível em:

```
https://<o-teu-username>.github.io/epal-demo/
```

A secção Pages mostra o URL exacto quando estiver pronto (pode ser necessário refrescar a página).

---

## URL do Chatbot (Orchestrate)

O assistente EPAL já está publicado no watsonx Orchestrate:

```
https://eu-de.watson-orchestrate.cloud.ibm.com/instances/39b5348f-fa46-4018-9506-957a31916cb1
```

Login → **AI agents** → `epal_demo_assistente` → botão **Preview** (canto superior direito)

---

## Checklist para a demo

- [ ] Dashboard aberto: `https://<username>.github.io/epal-demo/`
- [ ] Chatbot aberto: Orchestrate → AI agents → epal_demo_assistente → Preview
- [ ] Duas abas no browser, lado a lado
- [ ] Testar uma vez antes da reunião: escrever `29612003` no chatbot

---

*Em caso de problema: o dashboard também funciona offline (abrir o `index.html` directamente no browser como plano B)*
