# DevOps-project

[![CI](https://github.com/Baboumohamed/DevOps-project/actions/workflows/ci.yml/badge.svg)](https://github.com/Baboumohamed/DevOps-project/actions/workflows/ci.yml)

## Run locally

```powershell
pip install -r requirements.txt
uvicorn app.main:app --reload
pytest
```

## Metrics

```powershell
curl http://127.0.0.1:8000/metrics
```

## Logging

Every request (except `/metrics`) emits one structured JSON line to stderr with an `X-Request-ID` header returned in the response:

```json
{"timestamp": "2026-12-19T15:22:33.075404+00:00", "level": "INFO", "logger": "notes_api", "message": "request completed", "method": "GET", "path": "/health", "status": 200, "duration_ms": 2.16, "request_id": "d5152142-03d8-464b-9fdd-85116266cbee"}
```

## Tracing

By default, OpenTelemetry spans are printed to stdout via `ConsoleSpanExporter` (excluding `/metrics`). Each request log line includes a 32-char hex `trace_id` matching the active span:

```powershell
uvicorn app.main:app --reload
```

To export traces over OTLP HTTP (e.g., to Jaeger or an OpenTelemetry Collector), set `OTEL_EXPORTER_OTLP_ENDPOINT`:

```powershell
$env:OTEL_EXPORTER_OTLP_ENDPOINT = "http://localhost:4318"
uvicorn app.main:app --reload
```

## Docker

Build and run the API container standalone:

```powershell
docker build -t notes-api:local .
docker run --rm -p 8000:8000 notes-api:local
```

Start the full local observability stack (API, Prometheus, Grafana, Jaeger):

```powershell
docker compose up -d --build
docker compose ps
```

Stop the stack:

```powershell
docker compose down
```

### Local URLs

- **API docs (Swagger UI):** http://localhost:8001/docs
- **Prometheus:** http://localhost:9090 (targets: http://localhost:9090/targets)
- **Grafana:** http://localhost:3000 (default credentials: `admin` / `admin`; dashboard: **Notes API**)
- **Jaeger UI:** http://localhost:16686 (service: `notes-api`)

## Security

Every push and pull request to `main` runs a parallel `sast` job in GitHub Actions (`.github/workflows/ci.yml`):

- **Bandit** (`bandit==1.9.4`): scans `app/` for common Python security issues. Low-severity findings are reported; **Medium or High** findings (`-ll`) fail the build.
- **Semgrep** (`semgrep==1.190.0`): scans `app/` with `p/python` and `p/owasp-top-ten` rulesets and fails the build on blocking findings (`--error`).
- **Reports:** `bandit-report.json` and `semgrep-report.json` are always uploaded as the `sast-reports` workflow artifact (even if the scan fails).

In addition, `.github/workflows/dast.yml` runs a **DAST** scan using **OWASP ZAP** (`ghcr.io/zaproxy/zaproxy:2.17.1`) against the running container's OpenAPI schema (`http://api:8000/openapi.json`) on every push/pull request to `main` and via `workflow_dispatch`. Warnings do not fail the scan directly, but a gate step fails the build if any **High** (`riskcode: "3"`) alert is reported. HTML, JSON, and Markdown reports are always uploaded as the `dast-reports` workflow artifact.

## Kubernetes

Deploy the API to a local [kind](https://kind.sigs.k8s.io/) cluster (exposed on http://localhost:8080):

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

## CD

On every push to `main` (or manual `workflow_dispatch`), `.github/workflows/cd.yml` runs two jobs (never on pull requests):

1. **`publish`**: builds the Docker image and pushes `<dockerhub-username>/notes-api` to Docker Hub tagged with `latest`, `sha-<short-sha>`, and `<full-sha>` using repository secrets `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN`.
2. **`deploy`**: creates a `kind` cluster using `k8s/kind-config.yaml`, applies the manifests in `k8s/`, overrides the deployment image in the runner to the published SHA tag, waits for rollout, and smoke-tests `/health` and `/metrics` on `http://localhost:8080`.

Pull and run the published image locally:

```powershell
docker run -p 8000:8000 <dockerhub-username>/notes-api:latest
```
