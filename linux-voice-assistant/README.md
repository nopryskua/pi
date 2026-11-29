# Linux Voice Assistant

For Home Assist

```bash
LVA_VERSION=$(curl -fsSL \
  https://api.github.com/repos/OHF-Voice/linux-voice-assistant/releases/latest \
  | jq -r .tag_name)

echo "$LVA_VERSION"
BASE_URL="https://raw.githubusercontent.com/OHF-Voice/linux-voice-assistant/refs/tags/$LVA_VERSION"

curl -fsSL "$BASE_URL/docker-compose.yml" -o docker-compose.yml
curl -fsSL "$BASE_URL/.env.example" -o .env.example

cp .env.example .env
```

Minor tweaks

```bash
ENABLE_THINKING_SOUND="1"
```

Run

```bash
docker compose pull
docker compose up -d
```
