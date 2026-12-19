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


def test_update_note() -> None:
    created = client.post("/notes", json={"title": "Original", "content": "Body"}).json()
    response = client.put(
        f"/notes/{created['id']}",
        json={"title": "Updated", "content": "New body"},
    )
    assert response.status_code == 200
    updated = response.json()
    assert updated["id"] == created["id"]
    assert updated["title"] == "Updated"
    assert updated["content"] == "New body"
    assert updated["created_at"] == created["created_at"]
    assert client.get(f"/notes/{created['id']}").json() == updated


def test_update_note_not_found() -> None:
    response = client.put("/notes/999", json={"title": "Missing", "content": "Body"})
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
