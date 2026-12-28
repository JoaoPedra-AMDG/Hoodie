# Seven Threads

A shared hoodie design notebook for Troy, Jude, Joao, Bella, Clara, Gianna and Rosa. The web client is Flutter and Dart. A Dart HTTP server serves the production web build and stores contributions in SQLite.

## Features

- Name selection and a personal access code, remembered in the current browser tab.
- Six recipient cards per participant, with live contribution counts.
- Messages and image descriptions, including optional AI-generated SVG artwork and regeneration before submission.
- Review and edit your own entries about other people.
- A separate organizer view with per-recipient text exports and SVG downloads.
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
| `DATABASE_PATH` | SQLite file path on a persistent volume |
| `PORT` | HTTP port, default 8080 |
| `OPENAI_API_KEY` | Optional OpenAI API key for artwork generation |
| `OPENAI_MODEL` | Structured-output model, default `gpt-4.1-mini` |
| `WEB_ROOT` | Optional path to the Flutter web build |
| `DEV_ORIGIN` | Optional exact Flutter development origin |

Sessions last 24 hours and are stored in SQLite. Browser tab session storage retains the participant token through reloads. Switching person clears it locally.

## SVG generation

Set `OPENAI_API_KEY` on the server and choose a model that supports structured outputs. The server requests vector primitives through the Responses API and renders them into a standalone SVG. The contributor can preview and regenerate the illustration. Only server-generated drafts can be attached to an entry.

If the key is missing, the request fails, or the response cannot be rendered, the app allows the original description to be saved with pending status. The author can edit that entry and generate artwork later. Generation incurs the configured provider’s usage charges. Review the SVG with the printer before production, especially for embroidery.

## Deployment

### Render

The included `render.yaml` defines a Docker web service and a persistent disk. The Starter compute plan and disk incur hosting charges. Connect the private repository in Render and create a Blueprint from the `main` branch. Review the plan and costs before applying it.

Supply `PARTICIPANT_CODES` as a JSON object and `ORGANIZER_CODE` as a separate value. Supply `OPENAI_API_KEY` if AI artwork is needed. Leave it empty to use pending descriptions. Render provides the public HTTPS URL after the service starts. Check `/api/health` on that URL after deployment.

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

## Checks

```sh
flutter analyze --no-pub
flutter test --no-pub
flutter build web --release --no-web-resources-cdn
cd server
dart analyze
dart run test/integration_test.dart
```

The API integration test uses an in-memory SQLite database and a test artwork generator. It checks all seven participant views, self-contribution prevention, message and image submission, counts, edits and organizer exports. It does not call the paid AI service. Flutter tests cover the mobile participant flow and both entry types. GitHub Actions runs these checks on pushes and pull requests.
