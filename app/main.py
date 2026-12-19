import json
import logging
import os
import time
import uuid
from datetime import datetime, timezone
from itertools import count

from fastapi import FastAPI, HTTPException, Request, Response, status
from opentelemetry import trace
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor, ConsoleSpanExporter, SimpleSpanProcessor
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from pydantic import BaseModel, Field

_STD_ATTRS = frozenset(logging.LogRecord("", 0, "", 0, "", (), None).__dict__)


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        data = {"timestamp": datetime.now(timezone.utc).isoformat(), "level": record.levelname, "logger": record.name, "message": record.getMessage()}
        data.update({k: v for k, v in record.__dict__.items() if k not in _STD_ATTRS})
        if record.exc_info:
            data["exception"] = self.formatException(record.exc_info)
        return json.dumps(data, default=str)


_handler = logging.StreamHandler()
_handler.setFormatter(JsonFormatter())
logger = logging.getLogger("notes_api")
logger.setLevel(logging.INFO)
logger.handlers = [_handler]

provider = TracerProvider(resource=Resource.create({"service.name": "notes-api"}))
if os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT"):
    provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))
else:
    provider.add_span_processor(SimpleSpanProcessor(ConsoleSpanExporter()))
trace.set_tracer_provider(provider)
tracer = trace.get_tracer(__name__)

app = FastAPI(title="Notes API", version="1.0.0")
FastAPIInstrumentor.instrument_app(app, excluded_urls="/metrics")

REQUEST_COUNT = Counter("http_requests_total", "Total HTTP requests", ["method", "path", "status"])
REQUEST_LATENCY = Histogram("http_request_duration_seconds", "HTTP request latency in seconds", ["method", "path"])


@app.middleware("http")
async def record_metrics(request: Request, call_next) -> Response:
    if request.url.path == "/metrics":
        return await call_next(request)
    start, request_id = time.perf_counter(), str(uuid.uuid4())
    ctx = trace.get_current_span().get_span_context()
    trace_id = f"{ctx.trace_id:032x}" if ctx.is_valid else None
    try:
        response = await call_next(request)
    except Exception:
        logger.exception("unhandled error", extra={"method": request.method, "path": request.url.path, "request_id": request_id, "trace_id": trace_id})
        raise
    route = request.scope.get("route")
    path, duration = route.path if route else request.url.path, time.perf_counter() - start
    REQUEST_COUNT.labels(request.method, path, response.status_code).inc()
    REQUEST_LATENCY.labels(request.method, path).observe(duration)
    level = logging.ERROR if response.status_code >= 500 else logging.WARNING if response.status_code >= 400 else logging.INFO
    logger.log(level, "request completed", extra={"method": request.method, "path": path, "status": response.status_code, "duration_ms": round(duration * 1000, 2), "request_id": request_id, "trace_id": trace_id})
    response.headers["X-Request-ID"] = request_id
    return response


class NoteCreate(BaseModel):
    title: str = Field(..., min_length=1, max_length=200)
    content: str = Field(..., min_length=1)


class Note(NoteCreate):
    id: int
    created_at: datetime


notes: dict[int, Note] = {}
_id_counter = count(1)


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/metrics")
def metrics() -> Response:
    return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/notes", response_model=list[Note])
def list_notes() -> list[Note]:
    return list(notes.values())


@app.post("/notes", response_model=Note, status_code=status.HTTP_201_CREATED)
def create_note(payload: NoteCreate) -> Note:
    note_id = next(_id_counter)
    note = Note(
        id=note_id,
        title=payload.title,
        content=payload.content,
        created_at=datetime.now(timezone.utc),
    )
    notes[note_id] = note
    return note


@app.get("/notes/{note_id}", response_model=Note)
def get_note(note_id: int) -> Note:
    with tracer.start_as_current_span("notes.lookup") as span:
        span.set_attribute("note_id", note_id)
        note = notes.get(note_id)
    if note is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Note {note_id} not found",
        )
    return note


@app.delete("/notes/{note_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_note(note_id: int) -> Response:
    if note_id not in notes:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Note {note_id} not found",
        )
    del notes[note_id]
    return Response(status_code=status.HTTP_204_NO_CONTENT)
