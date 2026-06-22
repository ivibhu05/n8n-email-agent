# n8n Gmail Auto Reply Agent — Local Setup

## Architecture

```
[Gmail Inbox] → [Gmail Trigger (poll)] → [Filter no-reply] → [AI Draft Reply] → [Gmail Send Reply] → [Mark as Read]
```

## Prerequisites

- Docker + Docker Compose installed
- A Google Cloud project with Gmail API enabled
- An OpenAI API key (or swap the AI node for another LLM)

---

## Step 1 — Generate your encryption key

```bash
openssl rand -hex 32
```

Paste the output into `.env` as `N8N_ENCRYPTION_KEY`.

---

## Step 2 — Start n8n

```bash
docker compose up -d
```

n8n will be available at: http://localhost:5678

---

## Step 3 — Set up Gmail OAuth2 credentials

### 3a. Create a Google Cloud OAuth2 App

1. Go to https://console.cloud.google.com
2. Create a new project (or use an existing one)
3. Enable the **Gmail API**: APIs & Services → Library → search "Gmail API" → Enable
4. Go to **APIs & Services → Credentials → Create Credentials → OAuth 2.0 Client ID**
5. Application type: **Web application**
6. Add Authorized redirect URI:
   ```
   http://localhost:5678/rest/oauth2-credential/callback
   ```
7. Copy the **Client ID** and **Client Secret**

### 3b. Add credentials in n8n

1. Open http://localhost:5678
2. Go to **Settings → Credentials → New**
3. Search for **Gmail OAuth2**
4. Enter your Client ID and Client Secret
5. Click **Connect my account** and authorize with your Google account
6. Save the credential — name it `Gmail OAuth2`

---

## Step 4 — Set up OpenAI credentials (for AI replies)

1. Get your API key from https://platform.openai.com/api-keys
2. In n8n: **Settings → Credentials → New → OpenAI API**
3. Paste your API key, save as `OpenAI API`

> **No OpenAI?** You can replace the AI node with a simple Set node to return a static template reply.

---

## Step 5 — Import the workflow

1. In n8n, go to **Workflows → Import from File**
2. Select `workflows/auto-reply.json`
3. Open the imported workflow

---

## Step 6 — Wire up credentials in the workflow

For each node that shows a credential warning:
- **Gmail Trigger** → select `Gmail OAuth2`
- **Send Reply** → select `Gmail OAuth2`
- **Mark as Read** → select `Gmail OAuth2`
- **AI Draft Reply** → select `OpenAI API`

---

## Step 7 — Test & Activate

1. Click **Test Workflow** to trigger a manual run (send yourself a test email first)
2. Verify the reply looks correct in your Gmail Sent folder
3. Toggle the workflow **Active** to start auto-polling every minute

---

## Customizing the AI prompt

Open the **AI Draft Reply** node and edit the `system` message to:
- Change the tone (formal, casual, etc.)
- Add your name or company name to the signature
- Restrict which email topics get auto-replied
- Add out-of-office date ranges

---

## Stopping / restarting

```bash
# Stop
docker compose down

# Restart (preserves data in the n8n_data volume)
docker compose up -d

# View logs
docker compose logs -f n8n
```

---

## Skipping AI (static template reply)

Replace the **AI Draft Reply** node with a **Set** node:

```
Field: reply_body
Value: Thank you for your email. I've received your message and will get back to you within 24 hours.

Best regards,
Vibhanshu
```

Then update the **Send Reply** node to use `{{ $json.reply_body }}` instead of `{{ $json.message.content }}`.
