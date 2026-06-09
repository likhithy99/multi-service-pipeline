# Multi-Service Pipeline

A fully containerised todo application with end-to-end automation:
**code → Docker images → Terraform VM → Ansible configuration → GitHub Actions CI/CD**.

The deployment target is a local **Multipass Ubuntu VM** (zero cost, runs on your Mac/Linux host).
Every infra piece is written to be cloud-portable — swapping the Multipass provider for AWS/DigitalOcean/GCP requires changing ≤ 10 lines of Terraform and zero Ansible/CI lines.

---

## Full Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          Developer Laptop                               │
│                                                                         │
│  ┌──────────┐   git push    ┌──────────────────────────────────────┐   │
│  │  Source  │ ────────────► │        GitHub Actions                │   │
│  │  Code    │               │                                      │   │
│  └──────────┘               │  CI (every push / PR)                │   │
│       │                     │  ├─ Build frontend image             │   │
│       │ terraform apply     │  ├─ Build API image                  │   │
│       ▼                     │  ├─ docker compose up -d             │   │
│  ┌──────────────────┐       │  └─ CRUD smoke tests                 │   │
│  │   Terraform      │       │                                      │   │
│  │  (Multipass)     │       │  CD (push to main only)              │   │
│  │                  │       │  ├─ rsync files → VM                 │   │
│  │  provisions VM ──┼──┐    │  ├─ SSH: docker compose up --build  │   │
│  └──────────────────┘  │    │  └─ health check                     │   │
│                         │    └─────────────────┬────────────────────┘   │
│  ┌──────────────────┐  │                       │ SSH deploy             │
│  │    Ansible       │  │                       │                        │
│  │                  │  │                       │                        │
│  │  base   role     │  │ VM IP                 │                        │
│  │  docker role ────┼──┘                       │                        │
│  │  app    role     │                           │                        │
│  └──────────────────┘                           │                        │
└─────────────────────────────────────────────────┼────────────────────────┘
                                                  │
                          ┌───────────────────────▼────────────────────────┐
                          │         Multipass Ubuntu VM  (local)           │
                          │                                                │
                          │   ┌─────────────────────────────────────────┐  │
                          │   │  Docker Compose Stack  :8090            │  │
                          │   │                                         │  │
                          │   │  NGINX ──── / ────► frontend:80         │  │
                          │   │         └── /api ─► api:3000            │  │
                          │   │                        │                │  │
                          │   │              ┌─────────┴──────────┐     │  │
                          │   │              ▼                    ▼     │  │
                          │   │          mongo:27017         redis:6379 │  │
                          │   │          (named vol)         (cache)    │  │
                          │   └─────────────────────────────────────────┘  │
                          └────────────────────────────────────────────────┘

           Cloud-portable: replace multipass_instance → aws_instance /
           digitalocean_droplet / google_compute_instance. Ansible & CI unchanged.
```

---

## Tech Stack

| Layer            | Technology                                          |
|------------------|-----------------------------------------------------|
| Frontend         | React 18, Vite 5 (multi-stage build → nginx:alpine) |
| API              | Node.js 20, Express 4, Mongoose 8                   |
| Cache            | Redis 7                                             |
| Database         | MongoDB 7 (named volume)                            |
| Reverse Proxy    | Nginx 1.27                                          |
| Containers       | Docker / Docker Compose v2                          |
| VM Provisioning  | Terraform ≥ 1.6 + larstobi/multipass provider       |
| Configuration    | Ansible ≥ 2.15                                      |
| CI/CD            | GitHub Actions                                      |
| Local VM         | Multipass (Ubuntu 22.04)                            |

---

## Repository Layout

```
multi-service-pipeline/
├── frontend/                  # React/Vite SPA (Phase A)
├── api/                       # Express REST API (Phase A)
├── nginx/nginx.conf           # Reverse-proxy config (Phase A)
├── docker-compose.yml         # Full local stack (Phase A)
│
├── terraform/                 # VM provisioning (Phase B)
│   ├── versions.tf            # Provider requirements
│   ├── variables.tf           # Input vars (CPU, RAM, SSH key …)
│   ├── main.tf                # multipass_instance + cloud equivalents
│   ├── outputs.tf             # vm_ip output
│   ├── cloud-init.yml.tpl     # SSH key injection template
│   └── terraform.tfvars.example
│
├── ansible/                   # VM configuration & deployment (Phase B)
│   ├── ansible.cfg
│   ├── site.yml               # Master playbook
│   ├── inventory/hosts.yml    # Target host (fill vm_ip here)
│   ├── group_vars/all.yml     # Shared variables
│   └── roles/
│       ├── base/              # OS packages, fail2ban
│       ├── docker/            # Docker CE + Compose plugin
│       └── app/               # rsync + docker compose up
│
└── .github/workflows/         # CI/CD (Phase B)
    ├── ci.yml                 # Build + smoke test on every push
    └── cd.yml                 # Deploy to VM on push to main
```

---

## Phase A — Local Docker Compose

### Prerequisites
- Docker Desktop (or Docker Engine + Compose plugin)

### Run

```bash
cd multi-service-pipeline

# First run — builds images
docker compose up --build

# Subsequent runs
docker compose up -d

# Tail logs
docker compose logs -f

# Stop (keeps MongoDB data)
docker compose down

# Stop + wipe data
docker compose down -v
```

**Access:** http://localhost:8090

### API quick-reference

```bash
# Health
curl -s http://localhost:8090/health | jq

# Create
curl -s -X POST http://localhost:8090/api/todos \
  -H "Content-Type: application/json" \
  -d '{"title":"Buy groceries"}' | jq

# List (served from Redis cache after first call)
curl -s http://localhost:8090/api/todos | jq

# Update  (replace <id>)
curl -s -X PUT http://localhost:8090/api/todos/<id> \
  -H "Content-Type: application/json" \
  -d '{"title":"Buy groceries","completed":true}' | jq

# Delete
curl -s -X DELETE http://localhost:8090/api/todos/<id> | jq
```

---

## Phase B — Infrastructure Automation

### Prerequisites

| Tool         | Install                                          | Min version |
|--------------|--------------------------------------------------|-------------|
| Multipass    | https://multipass.run                            | 1.13        |
| Terraform    | https://developer.hashicorp.com/terraform/install | 1.6         |
| Ansible      | `pip install ansible`                            | 2.15        |

---

### Step 1 — Generate an SSH key pair

This key pair is used by Terraform (cloud-init), Ansible, and GitHub Actions:

```bash
# Create a dedicated key — do NOT reuse your personal key
ssh-keygen -t ed25519 -f ~/.ssh/multipass_key -N ""

# Verify
cat ~/.ssh/multipass_key.pub   # → paste this into terraform.tfvars
```

---

### Step 2 — Terraform: provision the VM

```bash
cd terraform

# Copy and edit the example vars file
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars and set ssh_public_key to the output of:
#   cat ~/.ssh/multipass_key.pub

# Initialise providers (downloads larstobi/multipass + hashicorp/local)
terraform init

# Preview what will be created
terraform plan

# Provision the VM (takes ~60s)
terraform apply

# Get the VM's IP address — you'll need this for the next steps
terraform output -raw vm_ip
# Example output: 192.168.64.10

# To destroy the VM when done
terraform destroy
```

The provisioned VM is a stock Ubuntu 22.04 with your SSH key in
`~/.ssh/authorized_keys` on the `ubuntu` user.

#### Cloud portability

To target a real cloud provider, open `terraform/main.tf` and replace the
`multipass_instance` block with the commented AWS or DigitalOcean example.
Change the `required_providers` block in `versions.tf` to match.
**Nothing else in the project changes.**

---

### Step 3 — Ansible: configure and deploy

```bash
cd ansible

# Export the VM IP from Terraform (or copy it manually)
export VM_IP=$(terraform -chdir=../terraform output -raw vm_ip)

# ── Full first-time run (all three roles) ─────────────────────────────────
ansible-playbook site.yml -e "server_ip=$VM_IP"

# ── Selective runs via tags ───────────────────────────────────────────────

# OS packages + fail2ban only
ansible-playbook site.yml -e "server_ip=$VM_IP" --tags base

# Install/upgrade Docker only
ansible-playbook site.yml -e "server_ip=$VM_IP" --tags docker

# Redeploy application only (fastest, ~30s)
ansible-playbook site.yml -e "server_ip=$VM_IP" --tags app

# ── Verify ────────────────────────────────────────────────────────────────
curl http://$VM_IP:8090/health
```

After the playbook completes, the full stack is running on the VM and reachable
at **http://\<vm_ip\>:8090**.

#### What each role does

| Role   | Tags              | Actions                                               |
|--------|-------------------|-------------------------------------------------------|
| base   | `base`, `upgrade` | `apt upgrade`, curl/git/rsync/fail2ban installed      |
| docker | `docker`          | Docker CE + Compose plugin from Docker's apt repo     |
| app    | `app`, `deploy`   | rsync source → VM, write `.env`, `docker compose up` |

---

### Step 4 — GitHub Actions CI/CD

#### Required secrets

In your GitHub repo → **Settings → Secrets and variables → Actions**, add:

| Secret            | Value                                          |
|-------------------|------------------------------------------------|
| `SSH_PRIVATE_KEY` | `cat ~/.ssh/multipass_key` (the private key)   |
| `SERVER_HOST`     | VM IP from `terraform output -raw vm_ip`       |
| `SERVER_USER`     | `ubuntu`                                       |

> The VM must be reachable from the GitHub Actions runner. For a local Multipass
> VM this means the runner can't reach it directly. Use a self-hosted runner or
> expose the VM via a tunnel (e.g. `cloudflared`/`ngrok`) for testing.
> On a real cloud VM with a public IP, everything works out-of-the-box.

#### CI workflow (`.github/workflows/ci.yml`)

Triggers on **every push and PR** to any branch:

1. **Build frontend image** — multi-stage Docker build with GHA layer cache
2. **Build API image** — same, separate cache scope
3. **`docker compose up -d`** — starts the full 5-service stack on the runner
4. **Health polling** — waits up to 120s for `/health` to return 200
5. **CRUD smoke tests** — POST → GET list → GET one → PUT → DELETE, fails on any non-2xx
6. **`docker compose down -v`** — always cleans up, even on failure

#### CD workflow (`.github/workflows/cd.yml`)

Triggers on **push to `main` only** (manual dispatch also available):

1. **Configure SSH** — writes `SSH_PRIVATE_KEY` secret to runner's `~/.ssh`
2. **rsync** — pushes changed files to `/opt/multi-service-pipeline` on the VM (excludes `.git`, `node_modules`, `terraform/`, `ansible/`)
3. **Write `.env`** — injects environment variables over SSH
4. **`docker compose up -d --build`** — rebuilds only changed images, restarts affected containers
5. **Health check** — polls `http://<SERVER_HOST>:8090/health` for up to 60s
6. **Cleanup** — removes the SSH key from the runner

#### Concurrency guard

The CD job has `concurrency: group: deploy-${{ github.ref }}` with
`cancel-in-progress: false`, so a second push to main queues rather than
cancels the in-flight deploy — preventing partial deploys.

---

## Exact Run Order (end-to-end)

```
1.  ssh-keygen  →  generate ~/.ssh/multipass_key
2.  terraform init / plan / apply  →  VM is running, IP is known
3.  ansible-playbook site.yml  →  VM has Docker, app is running on VM
4.  git push origin main  →  GitHub Actions CI runs smoke tests
5.  (CI passes)  →  CD deploys latest code to VM automatically
```

---

## Caching Notes

- `GET /api/todos` responses are cached in Redis for 60 seconds.
- Any write (POST, PUT, DELETE) immediately invalidates the cache.
- The second `GET /api/todos` within 60s is noticeably faster (served from Redis).

---

## Stopping Everything

```bash
# Stop Phase A local stack
docker compose down

# Destroy the Multipass VM (also removes all containers on it)
terraform -chdir=terraform destroy

# Remove the local SSH key if no longer needed
rm ~/.ssh/multipass_key ~/.ssh/multipass_key.pub
```
