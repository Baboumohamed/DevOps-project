from datetime import datetime, timezone
from itertools import count

from fastapi import FastAPI, HTTPException, Response, status
from pydantic import BaseModel, Field

app = FastAPI(title="Notes API", version="1.0.0")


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
    note = notes.get(note_id)
    if note is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Note {note_id} not found",
        )
    return note


@app.put("/notes/{note_id}", response_model=Note)
def update_note(note_id: int, payload: NoteCreate) -> Note:
    note = notes.get(note_id)
    if note is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Note {note_id} not found",
        )
    updated_note = Note(
        id=note.id,
        title=payload.title,
        content=payload.content,
        created_at=note.created_at,
    )
    notes[note_id] = updated_note
    return updated_note


@app.delete("/notes/{note_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_note(note_id: int) -> Response:
    if note_id not in notes:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Note {note_id} not found",
        )
    del notes[note_id]
    return Response(status_code=status.HTTP_204_NO_CONTENT)
