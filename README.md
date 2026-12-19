# DevOps-project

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
