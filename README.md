# Seven Threads

A shared hoodie design notebook for Troy, Jude, Joao, Bella, Clara, Gianna and Rosa. The web client is Flutter and Dart. A Dart HTTP server serves the web build and stores contributions in SQLite or PostgreSQL.

## Features

- Name selection and a personal access code, remembered in the current browser tab.
- Six recipient cards per participant, with live contribution counts.
- Messages and image descriptions saved as written, with no AI service or API key.
- Review and edit your own entries about other people.
- A separate organizer view with Copy all text and text downloads for each recipient. Previously saved SVGs remain available to download.
- Automatic database migrations and seven seeded profiles on first startup.

The server derives the author from the session and excludes the participant’s own recipient records from dashboard and entry responses. Each participant has a separate access code. Keep the organizer code separate from participant codes. A person who shares their code can give someone else access to their view.

## Local setup

Requirements are Flutter 3.29.1 or a compatible newer SDK, Dart 3.7 or newer, and SQLite 3. On Linux install `libsqlite3-0`. On Windows make the SQLite DLL available to the Dart process if it is not already installed.

From the repository root, install dependencies and build the web app.

```sh
flutter pub get --enforce-lockfile
flutter build web --release --no-web-resources-cdn
cd server
dart pub get --enforce-lockfile
```

For a local demonstration, set `DEMO_MODE=true` and run the server from the `server` directory. The participant codes are their lowercase IDs and the organizer code is `organizer`. Demo mode is intended only for local use.

```sh
DEMO_MODE=true dart run bin/server.dart
```

In PowerShell, use `$env:DEMO_MODE='true'; dart run bin/server.dart`. Open `http://localhost:8080`. The database is created at `server/data/seven_threads.sqlite` when run from that directory.

For Flutter hot reload, run the server with `DEV_ORIGIN=http://localhost:7357` and launch Flutter from the repository root in another terminal.

```sh
flutter run -d chrome --web-port 7357 --dart-define=API_BASE=http://localhost:8080
```

Use the equivalent environment-variable syntax for your shell. The server does not load dotenv files automatically.

## Configuration

Copy `.env.example` as a reference and set the values in the hosting environment. Replace every example code with a unique private value. Do not enable demo mode in production.

| Variable | Purpose |
| --- | --- |
| `PARTICIPANT_CODES` | JSON object mapping the seven lowercase IDs to access codes |
| `ORGANIZER_CODE` | Separate code for the organizer view |
| `DATABASE_PATH` | SQLite file path on a persistent volume when `DATABASE_URL` is unset |
| `DATABASE_URL` | Optional PostgreSQL connection string, supplied to the server environment |
| `PORT` | HTTP port, default 8080 |
| `WEB_ROOT` | Optional path to the Flutter web build |
| `DEV_ORIGIN` | Optional exact Flutter development origin |

Sessions last 24 hours and are stored in the selected database. Browser tab session storage retains the participant token through reloads. Switching person clears it locally.

## Copying contributions

Open Organizer, enter the organizer code and choose a hoodie recipient. Select **Copy all text** to copy that person's messages and image descriptions, including contributor names, for pasting elsewhere. **Download text** saves the same content as a text file. Participants can also copy text on the other people's entry pages.

Image descriptions are stored for later design work. The app does not generate new SVGs or contact an AI service.

## Deployment

No Render account is required. Run the server on your own computer or any server you already have. For devices on the same network, open `http://<computer-ip>:8080` while the server is running. Access from outside that network requires a reachable hosted server. Keep the SQLite file on persistent storage.

### Docker

Build and run the included container with a persistent volume.

```sh
docker build -t seven-threads .
docker volume create seven-threads-data
docker run --env-file .env -e DATABASE_PATH=/data/seven_threads.sqlite \
  -p 8080:8080 -v seven-threads-data:/data seven-threads
```

Set the environment values in `.env` before running the command. Serve the application behind your hosting provider’s HTTPS endpoint. The Dart server serves both the Flutter build and API on the same origin. Run one instance against the SQLite volume. Back up the database using SQLite’s backup tooling or while the server is stopped. Migrations in `server/migrations` run on startup and are recorded in the database.

For a non-container deployment, build Flutter as above, install the server dependencies, set the environment variables, and run `dart run bin/server.dart` from `server`. Keep the built `build/web` directory alongside `server`, or set `WEB_ROOT`.

## Supabase and Cloudflare Pages

The [Seven Threads Supabase project](https://supabase.com/dashboard/project/gwfawoxshnkisltqldjb) has the initial [schema migration](supabase/migrations/20261228211401_seven_threads_schema.sql). The [session migration](supabase/migrations/20261228214316_session_storage.sql) is included in the repository and has not been applied to the hosted project.

The Dart server can use PostgreSQL when `DATABASE_URL` is set. Apply the migrations to the target database in filename order, skipping migrations already applied. Follow the [Supabase migration guide](https://supabase.com/docs/guides/deployment/database-migrations). Set the database connection string and participant and organizer codes in the server environment. No AI API key is required.

Cloudflare Pages can serve the Flutter web build. The Dart API needs a separate hosting runtime. Build the frontend with `--dart-define=API_BASE=https://YOUR-API-HOST` and publish `build/web` using [Pages Direct Upload](https://developers.cloudflare.com/pages/get-started/direct-upload/). Alternatively, the Dart server can serve the build on the same origin. See [Flutter web deployment](https://docs.flutter.dev/deployment/web).

**Hosted status** — The API has not been connected to the hosted database or published. The hosted project previously reported a data-access protection warning. Resolve that warning and verify the hosted participant and organizer flows before collecting real contributions.

### GitHub Pages frontend

The `gh-pages` branch contains a Flutter frontend build at [Seven Threads](https://joaopedra-amdg.github.io/Hoodie/). This build reports that the contribution service is unavailable until an API is hosted. GitHub Pages cannot run the Dart server.

Once the API is available, rebuild with `flutter build web --release --no-web-resources-cdn --base-href /Hoodie/ --dart-define=API_BASE=https://YOUR-API-HOST` and publish the contents of `build/web` to `gh-pages`. For a frontend-only status build, use `--dart-define=BACKEND_PENDING=true` in place of `API_BASE`.

### Direct Supabase client draft

The `codex/supabase-public-draft` branch contains a Flutter client for a shared contributions table. The proposed SQL is in `supabase/drafts/public_contributions.sql` and has **not** been applied. The proposed table would allow public reads and writes, including edits under any participant name. The interface filters the selected person's hoodie, but the database would not enforce that filter. Do not publish this build before the table's exposure has been explicitly approved.

The client accepts `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` as build-time Dart defines with `SUPABASE_MODE=true`. A publishable key included in a web build is visible to visitors. The local tests use simulated responses.

### PostgreSQL test

GitHub Actions checks SQL conversion and timestamp handling. For an end-to-end PostgreSQL test, use a fresh disposable PostgreSQL database with the migrations applied, set `TEST_DATABASE_URL`, then run `dart run test/integration_test.dart` from `server`. The test writes sample contributions and sessions. Do not point it at the hosted project.

## Checks

```sh
flutter analyze --no-pub
flutter test --no-pub
flutter build web --release --no-web-resources-cdn
cd server
dart analyze
dart run test/integration_test.dart
```

The API integration test checks all seven participant views, self-contribution prevention, message and image-description submission, counts, edits, organizer exports and file persistence. Flutter tests cover the mobile participant flow and both entry types. GitHub Actions runs these checks on pushes and pull requests.
