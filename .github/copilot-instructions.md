# Copilot instructions for UniNav

## Repository

UniNav is a D1 prototype: FastAPI backend in `backend/` and a modular Flutter app in `frontend/lib/`.

Read [README_D1.md](../README_D1.md) for setup and demo scope. Treat Building A map data, room labels, node coordinates, edge weights, and estimated distances as illustrative demonstration data. The OpenCV endpoint performs ORB feature extraction only; it does not recognize a room or locate the user. Do not claim surveyed data, live positioning, rerouting, reference-image recognition, or production AR.

## Backend

- Work primarily in `backend/main.py` and `backend/test_navigation.py`.
- Preserve the FastAPI routes and Pydantic response models unless the request explicitly changes the API contract.
- Keep `NODES`, `EDGES`, `DESTINATIONS`, destination `node_id` values, and Flutter start/destination options consistent.
- Preserve A* behavior and validate unknown nodes and disconnected routes. Add or update focused pytest coverage for behavior changes.
- Use appropriate FastAPI `HTTPException` status codes: `400` invalid route/input, `404` missing destination, `413` oversized vision upload, `500` unexpected image-processing failure.
- Keep the 8 MB vision upload limit and clearly describe feature extraction as not landmark recognition.

## Frontend

- Keep `frontend/lib/main.dart` as the entry point; keep pages under `frontend/lib/features/`, shared API/theme/UI code under `core/`, `theme/`, and `widgets/`.
- Preserve the responsive Material 3 layout and existing `UNINAV_API` `String.fromEnvironment` pattern.
- Keep dependency declarations in `frontend/pubspec.yaml`.
- Update backend map data, `/api/map`, route rendering, dropdown choices, and API consumers together whenever route or destination data changes.
- Keep async mounted guards and timeout/error handling.

## Commands

Backend:

```powershell
cd backend
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
.\run_local.ps1
.\.venv\Scripts\python.exe -m pytest -q
```

Frontend:

```powershell
cd frontend
flutter pub get
dart format lib
flutter analyze
flutter run -d chrome
```

Keep FastAPI running for Flutter verification. For a phone, run Uvicorn on `0.0.0.0` and use `flutter run --dart-define=UNINAV_API=http://YOUR_PC_IPV4:8000`.

For API changes, verify `/api/health`, `/api/destinations`, `/docs`, and `POST /api/route` with `{"start_node":"entrance","destination_id":"room_205"}`.
