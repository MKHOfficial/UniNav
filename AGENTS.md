# Agent Instructions for UniNav

## Project overview

UniNav is a small D1 prototype with two parts:

- `backend/main.py`: FastAPI API, an illustrative indoor graph, A* routing, and an initial OpenCV ORB image-processing endpoint.
- `frontend/lib/main.dart`: Flutter entry point; `frontend/lib/app.dart` owns app setup and the tab shell, with screens split under `frontend/lib/features/`.

The Building A floor plan, node coordinates, edges, destinations, room labels, distances, and start selection are demonstration data. Do not present them as surveyed or production-ready UOG data. The vision endpoint only extracts ORB features; it does not recognize rooms or determine a user's location.

## Work scope

- Preserve this prototype's current architecture unless the user explicitly requests restructuring.
- Keep backend changes in `backend/` and Flutter changes in `frontend/`.
- Keep each Flutter screen in its feature folder and shared API, theme, and UI code in `frontend/lib/core/`, `theme/`, and `widgets/`.
- Keep API and UI contracts synchronized. The Flutter UI consumes route, destination, building, start-node, and map-layout responses. AR can upload a still image for ORB feature extraction, but it does not identify landmarks or locate the user.
- Avoid claims or UI text that imply automatic positioning, validated campus distances, live rerouting, landmark recognition, or production AR.
- When replacing demonstration map data, keep `NODES`, `EDGES`, `DESTINATIONS`, `START_NODES`, `/api/map`, and route rendering consistent. The frontend map painter uses backend coordinates rather than a second hard-coded coordinate table.

## Backend conventions

- Use Python 3.12 with FastAPI, Pydantic, NumPy, and OpenCV; pinned NumPy may not have a wheel for newer Python releases.
- Run commands from `backend` unless a root-level script is introduced.
- Continue using type hints and concise, readable FastAPI route functions.
- Keep `NODES`, `EDGES`, and `DESTINATIONS` in sync. Every destination `node_id` must exist in `NODES`.
- Preserve A* behavior in `astar()` and add tests for routing changes, unknown nodes, disconnected graphs, and same-start/goal routes where relevant.
- Convert expected user/input failures into `HTTPException` with appropriate status codes. Use `400` for invalid route/input data, `404` for missing destinations, `413` for oversized uploads, and `500` for unexpected image-processing failures.
- Preserve the vision endpoint's honest limitation. It currently supports multipart image upload, 8 MB maximum size, decoded image validation, and ORB feature counting.
- Do not add secrets or environment-specific machine paths to source files.

## Frontend conventions

- Maintain the mobile-first Material 3 design in `frontend/lib/app.dart` and the feature screens under `frontend/lib/features/`, using the `material_ui` package for Material widgets on this Flutter SDK.
- Keep each page in its feature folder; put shared API, theme, and reusable UI code in `frontend/lib/core/`, `theme/`, and `widgets/` rather than rebuilding a monolithic `main.dart`.
- Keep the four-tab navigation and ensure maps render the route returned by the backend rather than a fixed sample path.
- Use `UNINAV_API` as the backend override:
  `--dart-define=UNINAV_API=http://YOUR_PC_IPV4:8000`
- Use `Api.get()` and `Api.post()` for backend calls. Preserve JSON and timeout handling.
- Keep widget state mounted guards for asynchronous work, especially `initState()` loads and widget updates.
- When changing API response shapes, update all UI consumers and route/map rendering together.
- Format Dart after edits and avoid adding dependencies unless necessary.

## Setup

Backend on Windows (Python 3.12 is recommended for the pinned NumPy/OpenCV versions):

```powershell
cd backend
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\run_local.ps1
```

Flutter:

```powershell
cd frontend
flutter pub get
dart format lib
flutter analyze
flutter run -d chrome
```

The Flutter demo requires FastAPI to remain running. On a physical phone, bind FastAPI to `0.0.0.0` and pass the PC IPv4 address through `UNINAV_API`.

## Verification

Backend tests:

```powershell
cd backend
.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
.\.venv\Scripts\python.exe -m pytest -q
```

Minimum frontend verification:

```powershell
cd frontend
dart format lib
flutter analyze
```

For API or routing changes, also verify:

- `GET /api/health`
- `GET /api/destinations`
- `POST /api/route` with `{"start_node":"entrance","destination_id":"room_205"}`
- `/docs` if the OpenAPI contract or request/response model changed

For vision changes, verify that empty uploads, oversized uploads, invalid image content, and valid images receive the documented responses.
