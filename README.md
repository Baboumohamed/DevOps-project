# DevOps-project (Notes API)

A containerized FastAPI Notes REST API delivered with end-to-end DevOps practices: automated testing, Prometheus metrics, structured JSON logging with `trace_id` correlation, OpenTelemetry distributed tracing (console or OTLP/Jaeger), Docker Compose observability stack, GitHub Actions CI/CD pipelines, SAST (Bandit & Semgrep), DAST (OWASP ZAP), and local Kubernetes deployment on `kind`.

[![CI](https://github.com/Baboumohamed/DevOps-project/actions/workflows/ci.yml/badge.svg)](https://github.com/Baboumohamed/DevOps-project/actions/workflows/ci.yml)
[![CD](https://github.com/Baboumohamed/DevOps-project/actions/workflows/cd.yml/badge.svg)](https://github.com/Baboumohamed/DevOps-project/actions/workflows/cd.yml)
[![DAST](https://github.com/Baboumohamed/DevOps-project/actions/workflows/dast.yml/badge.svg)](https://github.com/Baboumohamed/DevOps-project/actions/workflows/dast.yml)

## Features

Notes are stored in memory (`dict[int, Note]`) with Pydantic validation (`title`: 1–200 chars, `content`: non-empty string).

| Method | Path | Description | Status Codes |
| --- | --- | --- | --- |
| `GET` | `/health` | Service health check | `200` |
| `GET` | `/metrics` | Prometheus metrics in text exposition format | `200` |
| `GET` | `/notes` | List all notes | `200` |
| `POST` | `/notes` | Create a note | `201`, `422` |
| `GET` | `/notes/{note_id}` | Retrieve a single note (emits `notes.lookup` span) | `200`, `404`, `422` |
| `DELETE` | `/notes/{note_id}` | Delete a note | `204`, `404`, `422` |

## Architecture

```mermaid
flowchart LR
  subgraph Runtime["Runtime & Observability"]
    Client["Client"] --> API["Notes API (FastAPI :8000)"]
    API -->|"/metrics (5s scrape)"| Prom["Prometheus (:9090)"]
    Prom --> Graf["Grafana (:3000)"]
    API -->|"OTLP HTTP (:4318)"| Jaeger["Jaeger (:16686)"]
  end

  subgraph CICD["CI/CD Pipeline (GitHub Actions)"]
    PR["GitHub PR"] --> CI["CI: test, sast, docker-build"]
    PR --> DAST["DAST: OWASP ZAP"]
    CI --> Merge["Merge to main"]
    DAST --> Merge
    Merge --> CD["CD: publish to Docker Hub → deploy to kind"]
  end
```

## Project Structure

```text
.
├── .github/
│   ├── ISSUE_TEMPLATE/task.md
│   ├── pull_request_template.md
│   └── workflows/
│       ├── cd.yml
│       ├── ci.yml
│       └── dast.yml
├── app/
│   ├── __init__.py
│   └── main.py
├── k8s/
│   ├── deployment.yaml
│   ├── kind-config.yaml
│   ├── namespace.yaml
│   └── service.yaml
├── observability/
│   ├── grafana/
│   │   ├── dashboards/notes-api.json
│   │   └── provisioning/
│   │       ├── dashboards/dashboard.yml
│   │       └── datasources/prometheus.yml
│   └── prometheus.yml
├── scripts/
│   └── bootstrap_github.ps1
├── tests/
│   └── test_api.py
├── .dockerignore
├── .gitignore
├── Dockerfile
├── docker-compose.yml
├── pytest.ini
├── README.md
└── requirements.txt
```

## Run Locally

Create a virtual environment, install pinned dependencies, and start the server on port `8000`:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Interactive OpenAPI docs (Swagger UI): http://localhost:8000/docs

### PowerShell API Examples (`curl.exe`)

```powershell
curl.exe http://localhost:8000/health
curl.exe -X POST http://localhost:8000/notes -H "Content-Type: application/json" -d '{\"title\":\"test\",\"content\":\"hello\"}'
curl.exe http://localhost:8000/notes
curl.exe http://localhost:8000/notes/1
curl.exe -X DELETE http://localhost:8000/notes/1
```

## Tests

`pytest.ini` configures `pythonpath = .` and `testpaths = tests`. The suite in `tests/test_api.py` contains **17 tests** covering all CRUD and health endpoints, `404`/`422` validation paths, Prometheus metrics (including route-template labels), structured JSON logging, and `trace_id` log correlation.

```powershell
pytest
```

## Docker and Docker Compose

Build and run the API container standalone (`python:3.12-slim`, non-root user, Python `HEALTHCHECK`):

```powershell
docker build -t notes-api:local .
docker run --rm -p 8000:8000 notes-api:local
```

Start the full local observability stack (all images pinned in `docker-compose.yml`):

```powershell
docker compose up -d --build
docker compose ps
```

Stop the stack:

```powershell
docker compose down
```

### Stack URLs

- **API docs (Swagger UI):** http://localhost:8001/docs *(host port `8001` maps to container port `8000`)*
- **Prometheus:** http://localhost:9090 (targets: http://localhost:9090/targets; scrapes `api:8000/metrics` every `5s`)
- **Grafana:** http://localhost:3000 (default credentials: `admin` / `admin`; provisioned dashboard: **Notes API** with Request Rate, p95 Latency, and Error Rate panels)
- **Jaeger UI:** http://localhost:16686 (service: `notes-api`; receives OTLP HTTP on port `4318`)

## Observability

### Metrics

Exposed at `GET /metrics` in Prometheus text format (`/metrics` itself is excluded from instrumentation):

| Metric | Type | Labels |
| --- | --- | --- |
| `http_requests_total` | `Counter` | `method`, `path` (route template), `status` |
| `http_request_duration_seconds` | `Histogram` | `method`, `path` (route template) |

```powershell
curl.exe http://127.0.0.1:8000/metrics
```

### Structured JSON Logging

Every request (except `/metrics`) emits one JSON line to stderr and returns an `X-Request-ID` header. `4xx` responses log at `WARNING`, `5xx` and unhandled exceptions log at `ERROR` (with exception info), and all other requests log at `INFO`.

Sample log line:

```json
{"timestamp": "2026-12-19T15:36:56.776768+00:00", "level": "INFO", "logger": "notes_api", "message": "request completed", "method": "GET", "path": "/notes/{note_id}", "status": 200, "duration_ms": 1.83, "request_id": "57152b3e-a2eb-49fb-9dfd-735b7880f9e2", "trace_id": "3c6afd8873236564c2454c9e31c7f9f0"}
```

### Tracing

OpenTelemetry (`service.name="notes-api"`) instruments FastAPI excluding `/metrics`, adds a custom `notes.lookup` child span with attribute `note_id` inside `GET /notes/{note_id}`, and injects the 32-character hex `trace_id` into every JSON request log line for log/trace correlation.

- **Default (console):** uses `SimpleSpanProcessor(ConsoleSpanExporter())`.
- **OTLP HTTP (Jaeger/Collector):** set `OTEL_EXPORTER_OTLP_ENDPOINT` to switch to `BatchSpanProcessor(OTLPSpanExporter())`:

```powershell
$env:OTEL_EXPORTER_OTLP_ENDPOINT = "http://localhost:4318"
uvicorn app.main:app --reload
```

## Security

- **SAST (`.github/workflows/ci.yml`):**
  - **Bandit (`bandit==1.9.4`)**: scans `app/`; reports Low findings and fails the job on **Medium or High** findings (`-ll`).
  - **Semgrep (`semgrep==1.190.0`)**: scans `app/` with `p/python` and `p/owasp-top-ten` rulesets and fails on blocking findings (`--error`).
  - Reports (`bandit-report.json`, `semgrep-report.json`) are always uploaded as the `sast-reports` artifact.
- **DAST (`.github/workflows/dast.yml`):**
  - **OWASP ZAP (`ghcr.io/zaproxy/zaproxy:2.17.1`)**: runs `zap-api-scan.py` against `http://api:8000/openapi.json` on an isolated Docker network. Warnings do not fail the scan (`-I`), but a gate step fails the job on any **High** alert (`riskcode: "3"`).
  - HTML, JSON, and Markdown reports are always uploaded as the `dast-reports` artifact.
- **Container hardening:**
  - `Dockerfile` runs as non-root user `appuser`.
  - `k8s/deployment.yaml` sets `runAsNonRoot: true`, `runAsUser: 1000`, `allowPrivilegeEscalation: false`, and `readOnlyRootFilesystem: true`, with CPU/memory requests (`50m`/`64Mi`) and limits (`250m`/`128Mi`).

## CI/CD

| Workflow | File | Triggers | Jobs |
| --- | --- | --- | --- |
| **CI** | `.github/workflows/ci.yml` | `push` / `pull_request` to `main` | `test` (pytest on Python 3.12), `sast` (Bandit + Semgrep, uploads `sast-reports`), `docker-build` (needs `test`, builds `notes-api:ci` and smoke-tests `/health`) |
| **CD** | `.github/workflows/cd.yml` | `push` to `main`, `workflow_dispatch` | `publish` (builds & pushes `latest`, `sha-<short>`, and full SHA tags to Docker Hub), `deploy` (needs `publish`, creates `kind` cluster `notes`, deploys published SHA tag, waits for rollout, smoke-tests `/health` & `/metrics`) |
| **DAST** | `.github/workflows/dast.yml` | `push` / `pull_request` to `main`, `workflow_dispatch` | `zap-scan` (builds `notes-api:dast`, runs ZAP API scan against `/openapi.json`, gates on High alerts, uploads `dast-reports`) |

Required repository secrets for `cd.yml` (names only — never committed):
- `DOCKERHUB_USERNAME`
- `DOCKERHUB_TOKEN`

## Kubernetes

Deploy locally to a [`kind`](https://kind.sigs.k8s.io/) cluster named `notes` (namespace `notes`, 2 replicas, NodePort `30080` mapped to `http://localhost:8080`, `prometheus.io/*` annotations):

```powershell
kind create cluster --config k8s/kind-config.yaml
docker build -t notes-api:local .
kind load docker-image notes-api:local --name notes
kubectl apply -f k8s/namespace.yaml -f k8s/deployment.yaml -f k8s/service.yaml
kubectl -n notes rollout status deployment/notes-api
kubectl -n notes get pods,svc -o wide
```

Verify the deployment:

```powershell
curl.exe http://localhost:8080/health
curl.exe -s http://localhost:8080/metrics | Select-Object -First 10
kubectl -n notes logs deploy/notes-api --tail 5
```

Delete the cluster when done:

```powershell
kind delete cluster --name notes
```

## Published Image

Pull and run the image published by `cd.yml`:

```powershell
docker pull <dockerhub-username>/notes-api:latest
docker run -p 8000:8000 <dockerhub-username>/notes-api:latest
```

## Development Workflow

- **One issue = one branch = one PR:** branch from `main` using conventional prefixes (e.g., `feat/`, `test/`, `build/`, `ci/`, `docs/`), link the issue in the PR template (`Closes #<number>`).
- **Conventional commits:** e.g., `feat(api): ...`, `test(observability): ...`, `build(k8s): ...`, `ci(security): ...`, `docs: ...`.
- **Branch protection:** protect `main` with pull request reviews and required status checks from CI/DAST before merging.
- **GitHub bootstrap:** labels, milestones, issues, and project board items are managed idempotently via `scripts/bootstrap_github.ps1`.
