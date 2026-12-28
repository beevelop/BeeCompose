# Claude Code

Remote [Claude Code](https://code.claude.com/) instance with remote control support. Run Claude Code 24/7 on your server and connect from the Claude mobile/web app.

## Prerequisites

1. Copy `.env.example` to `.env.claude-code` and fill in your values.

2. **For git access (optional):** Generate an SSH deploy key, add it to your repo, and set `DEPLOY_KEY_B64` in your env file. See [Git Repository](#git-repository) below.

## Quick Start

### Using bc CLI

```bash
# Deploy
bc claude-code up

# View logs
bc claude-code logs -f

# Stop
bc claude-code down
```

### Using OCI Artifact

```bash
# Deploy directly from GHCR
docker compose -f oci://ghcr.io/beevelop/claude-code:latest --env-file .env.claude-code up -d

# View logs
docker compose -f oci://ghcr.io/beevelop/claude-code:latest --env-file .env.claude-code logs -f

# Stop
docker compose -f oci://ghcr.io/beevelop/claude-code:latest --env-file .env.claude-code down
```

### Local Development

```bash
cd services/claude-code

# Deploy locally
docker compose --env-file .env.claude-code up -d

# View logs
docker compose --env-file .env.claude-code logs -f

# Stop
docker compose --env-file .env.claude-code down
```

## First Launch -- Interactive Login

Remote control mode requires an OAuth login (API keys are **not** supported). On first launch, you must attach to the container and complete the login flow:

1. **Start the container** (see Quick Start above).

2. **Attach to the running container:**
   ```bash
   docker attach claude-code
   ```

3. **Complete the OAuth login** -- the entrypoint will automatically run `claude auth login`. Follow the URL printed in the terminal to authenticate in your browser.

4. **Wait for `claude remote-control` to start** after login. Review any workspace trust prompt before continuing.

5. **Detach from the container** with `Ctrl+P` then `Ctrl+Q` (Docker's detach sequence). The container continues running in the background.

The health check looks for the Remote Control process. The container can show as unhealthy while waiting for login. Restarts reuse valid credentials from the `claude_config` volume.

## Credential Storage

Claude Code stores its credentials in these locations inside the container:

| Path | Purpose |
|------|---------|
| `/home/developer/.claude/.credentials.json` | OAuth tokens (access + refresh) |
| `/home/developer/.claude/` | Full config directory (credentials, settings, history) |

To persist credentials across container restarts, a volume is mounted at `/home/developer/.claude` (the `claude_config` volume in docker-compose.yml).

## Configuration

### Git Repository

To let Claude Code clone a repo and push changes, set up SSH deploy key authentication:

1. Generate a deploy key:
   ```bash
   ssh-keygen -t ed25519 -f deploy_key -N ""
   ```

2. Add `deploy_key.pub` as a **Deploy key** to your GitHub repo (Settings > Deploy keys > Add deploy key). Enable **Allow write access**.

3. Base64-encode the private key and add it to your `.env.claude-code`:
   ```bash
   # Encode (works on both macOS and Linux):
   base64 < deploy_key | tr -d '\n'
   ```
   ```bash
   DEPLOY_KEY_B64=LS0tLS1CRUdJTi...  # paste the base64 output here
   GIT_REPO=git@github.com:your-org/your-repo.git
   GIT_USER_NAME=Claude Code
   GIT_USER_EMAIL=claude@example.com
   ```

| Variable | Default | Description |
|----------|---------|-------------|
| `GIT_REPO` | *(empty)* | SSH clone URL (e.g., `git@github.com:your-org/your-repo.git`) |
| `GIT_BRANCH` | *(repo default)* | Branch to clone |
| `GIT_USER_NAME` | *(empty)* | Git commit author name |
| `GIT_USER_EMAIL` | *(empty)* | Git commit author email |
| `DEPLOY_KEY_B64` | *(empty)* | Base64-encoded SSH private key (ed25519) |

The deploy key is base64-encoded so it fits on a single line in the `.env` file. The entrypoint decodes it and writes it to `~/.ssh/id_ed25519` with restricted permissions at startup.

On first start, if `GIT_REPO` is set and `/workspace` is empty, the entrypoint clones the repository. On subsequent restarts the existing clone is reused.

Without a deploy key, the service still works for general Claude Code usage -- git features are simply unavailable.

### Optional Settings

| Variable | Default | Description |
|----------|---------|-------------|
| `CLAUDE_CODE_IMAGE` | [Compose default](docker-compose.yml) | Full image reference for an explicit pin |
| `CLAUDE_PERMISSION_MODE` | `acceptEdits` | Permission mode for `remote-control` (see below) |
| `CLAUDE_SESSION_NAME` | *(empty)* | Custom session title visible in claude.ai/code |
| `INIT_COMMAND` | *(empty)* | One-time setup command (runs once on first launch, tracked via stamp file) |
| `CLAUDE_EXTRA_ARGS` | *(empty)* | Extra flags for `claude remote-control` |

### Permission Modes

Controls what Claude Code can do without asking for confirmation:

| Mode | Behavior |
|------|----------|
| `default` | Prompts for all file edits and commands |
| `acceptEdits` | Auto-approves file edits, prompts for shell commands **(default)** |
| `auto` | Uses Claude Code’s automatic permission checks when available |
| `bypassPermissions` | Full autonomous / YOLO mode -- no prompts at all |
| `dontAsk` | Don't ask, fail instead of prompting |
| `plan` | Read-only planning mode -- no edits or commands |

To run fully autonomous:
```bash
CLAUDE_PERMISSION_MODE=bypassPermissions
```

### Init Command

The `INIT_COMMAND` variable lets you install additional tools into the container on first boot. It runs once and is tracked via a stamp file in the Claude config volume, so it won't re-run on subsequent container restarts.

```bash
# Create a Python environment in the persistent workspace
INIT_COMMAND="python3 -m venv /workspace/.venv"
```

## Volumes

| Volume | Container Path | Purpose |
|--------|---------------|--------|
| `claude_config` | `/home/developer/.claude` | Claude credentials, config, and history (persists login across restarts) |
| `claude_workspace` | `/workspace` | Project files (auto-cloned from `GIT_REPO`) |

## Connecting

Once the container is running, open Claude on iOS/Android or the web app, navigate to **Remote Control**, and attach to the running session. All code edits and tool executions happen inside the container on your server.

## Docker Image

The [v2026.12.3 release](https://github.com/beevelop/docker-claude/releases/tag/v2026.12.3) includes Claude Code 2.1.336 on Ubuntu 26.04 with Node.js 26, Python 3 and build tools. If your workspace uses native Node modules, check their Node.js 26 compatibility and rebuild them if needed.

Remove or update any `CLAUDE_CODE_IMAGE` pin in your deployment environment to use the new release. Keep the existing project name and volumes to reuse your login and workspace.
