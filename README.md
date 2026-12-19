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
