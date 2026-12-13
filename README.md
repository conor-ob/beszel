# beszel

[Beszel](https://beszel.dev) for the homelab server: its CPU, memory, swap, disk, network and temperatures, plus each container's CPU, memory and network, with history, in one dashboard.

```
agent (host network, reads the host and Docker)
  --SSH over a unix socket--> hub (dashboard and history, 127.0.0.1:8090)
  <-- Tailscale Serve, https://<server's Tailscale name>:8443
  <-- other stacks on the shared network dashboard, http://beszel:8090
```

| Service | Image | What it does |
| --- | --- | --- |
| `hub` | `henrygd/beszel` | The dashboard. It keeps the history and connects to the agent. |
| `agent` | `henrygd/beszel-agent-intel` | Reads the host's stats, the iGPU's use through `intel_gpu_top`, and each container's stats through the read-only Docker socket |

The iGPU's chart shows Quick Sync at work, such as Plex's hardware transcodes. The server's iGPU is on the `i915` driver, so the agent reads it with `intel_gpu_top`. That needs the card device and `CAP_PERFMON`, and Compose gives the agent both.

The hub connects to the agent over SSH through a unix socket the two share, so the agent listens on no port. The hub's port is bound to `127.0.0.1`, and nothing listens on the LAN.

A dashboard in another stack, such as Homarr in [`conor-ob/plex`](https://github.com/conor-ob/plex), reads the hub at `http://beszel:8090`. The hub joins the server's shared network `dashboard` with the alias `beszel`, besides its own stack's network. The homelab playbook creates that network before any stack deploys (homelab ADR-0031), and this stack only declares it as `external`. Callers use the alias, never the container name, so renaming the container breaks nothing. The agent doesn't join: it's on the host network and reads nothing from other stacks. Neither the tailnet address nor `host.docker.internal` works from another container: Tailscale Serve only accepts connections from the tailnet, and the hub's port is on the host's loopback.

Beszel's own alerts stay off. The server's alerts are homelab's ntfy pushes (homelab ADR-0013), and this dashboard is for looking, not for paging.

## Running on the host

The stack runs on the host's system Docker. [`conor-ob/homelab`](https://github.com/conor-ob/homelab)'s playbook sets it up and serves the dashboard on the tailnet. From then on every merge to `main` deploys within a minute (homelab ADR-0027): a root job fetches `main` into `/srv/stacks/beszel` and runs `docker compose up -d --wait`, which fails, and alerts, unless every container comes up healthy. Its log is `journalctl -u homelab-deploy@beszel`.

Open `https://<server's Tailscale name>:8443/` from any device on the tailnet, and sign in as the `beszel` item in 1Password.

To run Compose by hand, do it as root in the deploy clone: `cd /srv/stacks/beszel && sudo docker compose ps`.

### Secrets

[`.env.tpl`](.env.tpl) holds plain settings and `op://Homelab/...` references. The playbook renders it on the Mac with `op inject` and copies the result to `/srv/stacks/beszel/.env`. A new or rotated secret takes a playbook run; it doesn't deploy on merge. Both items live in the `Homelab` vault:

- **`beszel`**, a Login item. Its `username` (an email address) and `password` become the hub's first user. That only happens on a hub with no app data; after that, change the password in the dashboard and in the item together.
- **`beszel hub key`**, an SSH Key item (New Item → SSH Key → Generate, Ed25519). Compose writes its private key over the hub's `id_ed25519`, and the agent accepts only its public key. Because the agent's key comes from the same item, the two always match, even on a fresh hub. To rotate it, generate a new key in the item and run the playbook.

### Servers

[`config.yml`](config.yml) lists the servers the hub watches. The hub syncs it into its database on every start, so servers aren't added in the UI. A server missing from the file is deleted from the hub, with its history.

### Host layout

```
/srv/stacks/beszel     the deploy clone and its rendered .env (root only)
/srv/appdata/beszel    CONFIG_ROOT: the hub's history, users and settings (backed up)
```

The agent's own state is in a named volume, which a rebuild can lose: the agent rebuilds it.

## Running elsewhere

The agent needs an Intel GPU at `/dev/dri/card0`, as the server has, so it runs only on a Linux machine that has one. Docker Desktop's VM on a Mac has none. To run it, make the shared network once, then a `.env` with a throwaway key and user:

```bash
docker network create --internal dashboard
ssh-keygen -t ed25519 -N '' -C '' -f /tmp/beszel-key
cat > .env <<EOF
BESZEL_USER_EMAIL=me@example.com
BESZEL_USER_PASSWORD=change-me-please
BESZEL_HUB_PUBLIC_KEY=$(cat /tmp/beszel-key.pub)
BESZEL_HUB_PRIVATE_KEY="$(cat /tmp/beszel-key)"
EOF
docker compose up -d --wait   # then open http://localhost:8090
```

The hub's data goes in `./appdata`, which git ignores.

## Updating

Renovate bumps the pinned images by PR. Minor and patch bumps auto-merge between 05:00 and 07:59 Europe/Dublin, and a merged bump deploys within a minute. CI checks that `compose.yaml` resolves and every pinned image pulls. It doesn't start the stack, so it can't tell whether a new Beszel works.
