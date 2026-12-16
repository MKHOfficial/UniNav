# UniNav — D1 prototype

UniNav contains a Flutter Android frontend in `frontend/` and a FastAPI backend in `backend/`. The frontend loads destination and building data from FastAPI, requests A* routes, and shows the returned distance, time estimate, and instructions.

## Prototype limitations

The Building A floor plan, room names, graph coordinates, edges, and distances are illustrative demonstration data, not a surveyed UOG floor plan. The user manually chooses a start node. AR guidance opens a live camera preview and displays the route instruction; camera access requires permission and a supported browser/device. The optional frame analysis calls the vision endpoint, which extracts OpenCV ORB features only; it does not identify landmarks or locate the user.

The frontend supports Gmail and `@uog.edu.pk` addresses. Email/password registration asks for a name, Pakistani mobile number, and password, and verifies the matching address through Google Sign-In. A verified Google account can also create an account and sign in directly; these accounts may initially have no phone number or password. UniNav does not send verification email. Google verifies control of the email address, not UOG enrollment. The backend verifies Google ID tokens against the configured Web OAuth client ID before storing users and sessions in MongoDB database `uninav`. Passwords are hashed, and bearer session tokens are random, expire after seven days, and are stored only as hashes. The frontend stores the active token using Android secure storage.

Google account ownership does not confirm UOG student enrollment. Phone ownership is not verified. Use a unique password; do not reuse a university password. Before exposing registration beyond a trusted development environment, use HTTPS and add registration abuse controls and production deployment hardening.

## Start the backend

Use Python 3.12 for the pinned NumPy/OpenCV dependencies. In PowerShell:

```powershell
cd E:\UniNav_D1_Complete\backend
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\run_local.ps1
```

MongoDB must be running locally. The default connection is `mongodb://127.0.0.1:27017` with database name `uninav`; override them with `UNINAV_MONGODB_URI` and `UNINAV_MONGODB_DATABASE` if needed.

Google Sign-In uses the public Web OAuth client ID configured in `frontend/web/index.html` and the frontend's `UNINAV_GOOGLE_CLIENT_ID` build-time define. In Google Cloud Console, add `http://localhost:5000` as an authorized JavaScript origin. The backend uses the same public client ID by default; override it with `UNINAV_GOOGLE_CLIENT_ID` if needed. Android native sign-in also uses this Web client as its server client ID, but Google Cloud must have an Android OAuth client registered for package `com.uninav.uninav` and the SHA-1 signing certificate fingerprint used by the build. Do not include an Android OAuth client secret in the app. Start the frontend using:

```powershell
cd E:\UniNav_D1_Complete\frontend
flutter run -d chrome --web-hostname localhost --web-port 5000
```

For Android, pass the same Web OAuth client ID at build time if it differs from the configured default:

```powershell
flutter run -d <android-device> --dart-define=UNINAV_GOOGLE_CLIENT_ID=YOUR_WEB_CLIENT_ID
```

The launcher pins the working directory to this repository's `backend` folder and uses its `.venv`, preventing an unrelated `main.py` or Python environment from being selected. Check `http://127.0.0.1:8000/api/health`; API docs are at `http://127.0.0.1:8000/docs`.

## Start the frontend

Open a second PowerShell terminal for web development:

```powershell
cd E:\UniNav_D1_Complete\frontend
flutter pub get
dart format lib
flutter analyze
flutter run -d chrome
```

Keep the backend running. To build the web application:

```powershell
flutter build web --no-tree-shake-icons
```

`--no-tree-shake-icons` is a workaround for Windows policies that block Flutter's font-subsetting executable; it produces a larger build but does not change application behavior.

## Run on Android

Android platform support is included. On the Android emulator, the app defaults to `http://10.0.2.2:8000`, which reaches the development PC. Run:

```powershell
cd E:\UniNav_D1_Complete\frontend
flutter devices
flutter run -d <android-device>
```

For a physical Android phone, `127.0.0.1` refers to the phone. Find the PC's Wi-Fi IPv4 address with `ipconfig`, start FastAPI listening on the network, and pass that address to Flutter:

```powershell
cd E:\UniNav_D1_Complete\backend
.\run_local.ps1 -HostAddress 0.0.0.0
cd E:\UniNav_D1_Complete\frontend
flutter run -d <android-device> --dart-define=UNINAV_API=http://YOUR_PC_IPV4:8000
```

Connect both devices to the same Wi-Fi and allow Python through Windows Firewall on the private network. Cleartext HTTP is enabled only for Android debug builds; use HTTPS for release builds. Build a debug APK with `flutter build apk --debug`. Configure a production API URL with `--dart-define=UNINAV_API=https://YOUR_API_HOST` before producing a signed release.

## Verify

```powershell
cd E:\UniNav_D1_Complete\backend
.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
.\.venv\Scripts\python.exe -m pytest -q

cd E:\UniNav_D1_Complete\frontend
flutter test
```

The frontend uses these APIs:

- `GET /api/health`
- `GET /api/buildings`
- `GET /api/map` for the schematic node coordinates and walkable edges
- `GET /api/start-nodes`
- `GET /api/destinations`
- `POST /api/route` with `{"start_node":"entrance","destination_id":"room_205"}`

`POST /api/vision/recognize` accepts an image upload, limited to 8 MB, and reports image dimensions and detected features. It does not yet perform landmark matching.

## University API placeholders

These are UniNav-owned placeholder routes, not real UOG URLs. They provide a stable backend contract to connect to UOG services when the university supplies its documentation:

- `GET /api/university/v1/integration` reports placeholder status and lists the routes.
- `GET /api/university/v1/campuses` returns a clearly marked demo campus record.
- `GET /api/university/v1/auth/config` reports that official UOG sign-in is not enabled. The current UniNav email/password accounts use `/api/auth/*` instead.
- `POST /api/university/v1/auth/login` and `GET /api/university/v1/auth/callback` return HTTP 503 until the official sign-in flow is configured. The placeholder login-initiation request rejects credential fields; it does not accept or store passwords.
- `GET /api/university/v1/student/profile` and `GET /api/university/v1/directory` are profile and directory integration placeholders and return HTTP 503.

Open `/docs` while the backend is running to inspect and call these routes. Do not send real student credentials to UniNav. Once UOG provides its OIDC/API documentation, connect the provider behind these UniNav routes and preserve the response contract where possible.

## Local account API

- `GET /api/auth/config` reports registration and Google Sign-In configuration.
- `POST /api/auth/register` accepts `name`, `phone_number`, `email`, `password`, and `google_id_token`; it verifies the Google token and matching Gmail or `@uog.edu.pk` address, stores the account in MongoDB, and returns a bearer session. It does not send email.
- `POST /api/auth/google` signs in an existing MongoDB account or creates one from a verified Gmail or `@uog.edu.pk` Google identity. Google-created accounts can sign in without a phone number or password and should continue signing in with Google.
- `POST /api/auth/login` accepts `email` and `password`, and authenticates against the stored MongoDB user record.
- `GET /api/auth/me` returns the signed-in account; send the bearer token returned by registration or login.
- `POST /api/auth/logout` revokes the active session.

MongoDB collections and indexes are created automatically when the auth API is first used. Registration creates the MongoDB account immediately after validating the submitted fields; password values are stored only as hashes. The existing SQLite auth file contains no user records and is no longer used.

## Demo flow

1. Start FastAPI and confirm `/api/health`.
2. Run Flutter in Chrome.
3. Use Explore to search/filter backend destinations.
4. Open Map, select a starting point and destination, calculate a route, and open navigation.
5. Demonstrate the matching route request in Swagger.
6. Open AR guidance and grant camera permission to view the live preview. Use Analyze frame (ORB) to send a still image to the backend.
7. Describe map, positioning, distance, and vision limitations accurately; this prototype does not provide landmark matching or live positioning.
