import json
import logging
from itertools import count

import pytest
from fastapi.testclient import TestClient

from app import main

client = TestClient(main.app)


@pytest.fixture(autouse=True)
def reset_state() -> None:
    main.notes.clear()
    main._id_counter = count(1)


def test_health() -> None:
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_list_notes_empty() -> None:
    response = client.get("/notes")
    assert response.status_code == 200
    assert response.json() == []


def test_create_and_list_notes() -> None:
    create_resp = client.post("/notes", json={"title": "First", "content": "Hello"})
    assert create_resp.status_code == 201
    created = create_resp.json()
    assert created["id"] == 1
    assert created["title"] == "First"
    assert created["content"] == "Hello"
    assert "created_at" in created

    list_resp = client.get("/notes")
    assert list_resp.status_code == 200
    assert list_resp.json() == [created]


def test_get_note() -> None:
    created = client.post("/notes", json={"title": "Read me", "content": "Body"}).json()
    response = client.get(f"/notes/{created['id']}")
    assert response.status_code == 200
    assert response.json() == created


def test_get_note_not_found() -> None:
    response = client.get("/notes/999")
    assert response.status_code == 404


def test_delete_note() -> None:
    created = client.post("/notes", json={"title": "Temp", "content": "Delete me"}).json()
    delete_resp = client.delete(f"/notes/{created['id']}")
    assert delete_resp.status_code == 204
    assert client.get(f"/notes/{created['id']}").status_code == 404


def test_delete_note_not_found() -> None:
    response = client.delete("/notes/999")
    assert response.status_code == 404


@pytest.mark.parametrize(
    "payload",
    [
        {},
        {"title": "Missing content"},
        {"content": "Missing title"},
        {"title": "", "content": "Empty title"},
        {"title": "Empty content", "content": ""},
    ],
)
def test_create_note_invalid_payload(payload: dict) -> None:
    response = client.post("/notes", json=payload)
    assert response.status_code == 422


def test_get_note_invalid_id() -> None:
    response = client.get("/notes/not-an-int")
    assert response.status_code == 422


def test_metrics_endpoint() -> None:
    client.get("/health")
    response = client.get("/metrics")
    assert response.status_code == 200
    assert "http_requests_total" in response.text
    assert 'path="/metrics"' not in response.text


def test_metrics_uses_route_template() -> None:
    client.get("/notes/42")
    response = client.get("/metrics")
    assert response.status_code == 200
    assert 'path="/notes/{note_id}"' in response.text
    assert 'path="/notes/42"' not in response.text


def test_structured_json_logging(caplog: pytest.LogCaptureFixture) -> None:
    with caplog.at_level(logging.INFO, logger="notes_api"):
        response = client.get("/health")
    assert response.status_code == 200
    record = next(r for r in caplog.records if r.name == "notes_api")
    log_data = json.loads(main.JsonFormatter().format(record))
    assert log_data["method"] == "GET"
    assert log_data["path"] == "/health"
    assert log_data["status"] == 200
    assert log_data["request_id"] == response.headers["X-Request-ID"]


def test_log_contains_trace_id(caplog: pytest.LogCaptureFixture) -> None:
    with caplog.at_level(logging.INFO, logger="notes_api"):
        response = client.get("/notes/42")
    assert response.status_code == 404
    record = next(r for r in caplog.records if r.name == "notes_api")
    log_data = json.loads(main.JsonFormatter().format(record))
    assert isinstance(log_data["trace_id"], str)
    assert len(log_data["trace_id"]) == 32
    int(log_data["trace_id"], 16)
