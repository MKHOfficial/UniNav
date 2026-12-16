# UniNav frontend

The Flutter entry point is `lib/main.dart`; Android platform files are in `android/`, and page implementations live under `lib/features/`. The app uses the FastAPI service in the repository's `backend` folder. Android emulators default to the host backend at `10.0.2.2:8000`; physical devices need the development PC's LAN IP via `--dart-define=UNINAV_API=...`.

For setup, run commands, backend connection details, and prototype limitations, see the root [README_D1.md](../README_D1.md).

## Code structure

- `lib/main.dart` starts the app; `lib/app.dart` owns the theme, tab shell, and page registration.
- `lib/features/auth/` contains the campus account screen. It supports Gmail and `@uog.edu.pk` email/password registration with Google verification, plus direct Google account creation and sign-in. Direct Google-created accounts do not initially require a phone number or password. Google verification does not confirm UOG enrollment, and no verification email is sent. Android Google Sign-In uses the Web OAuth client as its server client ID; register Android package `com.uninav.uninav` and the signing certificate SHA-1 in Google Cloud before testing native sign-in.
- `lib/features/home/`, `explore/`, `map/`, `navigation/`, and `profile/` keep each screen with its feature-specific state and presentation.
- `lib/core/api.dart` centralizes backend requests and adds bearer tokens; `lib/core/auth_store.dart` securely stores the active token; `lib/core/profile_store.dart` persists per-account preferences, saved destinations, and navigation history locally.
- In Explore, use the bookmark icon to save a place; successful navigation routes appear in Profile history. Accessibility text-size settings apply across the app.
- `lib/theme/app_colors.dart` holds shared colors.
- `lib/widgets/app_widgets.dart` contains reusable interface components. Map and camera illustrations live with their features in `lib/features/map/floor_plan_painter.dart` and `lib/features/navigation/corridor_painter.dart`.
