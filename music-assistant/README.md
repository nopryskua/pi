# Music Assist

For Home Assist

```bash
docker compose pull
docker compose up -d
docker compose logs -f

sudo ufw allow from 192.168.1.0/24 \
  to any port 8095 proto tcp

sudo ufw allow from 192.168.1.0/24 \
  to any port 8097 proto tcp
```
