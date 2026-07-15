# JARVIS AI — Complete Project (Phases 1–7)

A premium, futuristic AI assistant. Full source code for a production-ready
Android app: FastAPI backend + Flutter frontend, covering chat, voice,
memory, images, files, and an AI agent with tool use.

> **You're on a phone with no PC** — see `DEPLOYMENT.md` for exactly how to
> get an installable APK/AAB using only GitHub's mobile app + GitHub Actions
> (this repo includes a ready-to-run cloud build workflow, no local Flutter
> install needed).

---

## Project structure

```
jarvis-ai/
├── .github/workflows/
│   └── build_android.yml     Cloud build → APK + AAB, no PC required
├── backend/                   FastAPI backend
│   ├── app/
│   │   ├── main.py
│   │   ├── core/               config, JWT security, rate limiting
│   │   ├── db/                  SQLAlchemy models + session
│   │   ├── api/routes/          auth, chat, settings, images, files, agent
│   │   └── services/            ai_service, agent tools, memory_service, file_service
│   ├── alembic/                 database migrations
│   ├── requirements.txt
│   ├── Dockerfile
│   └── .env.example
├── frontend/                  Flutter app (Android-first)
│   ├── pubspec.yaml
│   └── lib/
│       ├── main.dart
│       ├── theme/                design tokens (premium glass theme)
│       ├── screens/              login, chat, voice, memory, image, file, settings
│       ├── widgets/               message bubble, typing dots, holographic orb, history drawer
│       ├── services/              api_service, voice_service
│       └── models/
├── nginx/nginx.conf           Production reverse proxy config
├── docker-compose.yml         Local dev stack
├── docker-compose.prod.yml    Production stack (Nginx + backend + Postgres + Redis)
├── DEPLOYMENT.md              Play Store checklist + cloud build instructions
└── README.md
```

---

## What's implemented, by phase

| Phase | Status | Highlights |
|---|---|---|
| 1. Basic Chat | Done | Auth (JWT), streaming chat, conversation persistence |
| 2. Voice Assistant | Done | STT/TTS, holographic orb (idle/listening/speaking states), barge-in |
| 3. Memory | Done | Consent-based memory saving, view/delete UI, history drawer, auto-summarization |
| 4. Image AI | Done | Image understanding (vision Q&A), image generation |
| 5. File AI | Done | PDF/text upload -> summarize, key points, grammar fix, translate, email writing |
| 6. AI Agent | Done | Tool-calling loop: web search, weather, reminders |
| 7. Production Deployment | Done | Nginx, rate limiting, Alembic migrations, Docker prod stack, GitHub Actions APK/AAB build, Play Store checklist |

---

## 1. Backend — where to run it

You can't run Python on your phone directly, so pick one:
- **Free option**: deploy on Render or Railway — both support Docker deploys straight from a GitHub repo, configurable entirely from your phone's browser.
- **Full control**: any VPS (see `DEPLOYMENT.md` for the exact Docker Compose steps).

Either way: push this repo to GitHub, connect the platform to your repo, set the environment variables from `backend/.env.example` in their dashboard, and deploy. No local machine needed.

## 2. Frontend — build the APK/AAB entirely in the cloud

This repo ships Flutter's `lib/` and `pubspec.yaml` only (the native
`android/`/`ios/` folders are auto-generated on every build, so the repo
stays small and always matches the CI runner's current Flutter version).

1. Push this project to a GitHub repository — doable entirely from the GitHub mobile app.
2. In the repo, go to **Settings -> Secrets and variables -> Actions -> Variables** and add `API_BASE_URL` pointing at your deployed backend from step 1.
3. Go to the **Actions** tab -> "Build Android App" -> **Run workflow**.
4. When it finishes, open the run and download from **Artifacts**:
   - `jarvis-ai-apk` — install directly on your phone (Settings -> allow installs from your browser/files app)
   - `jarvis-ai-aab` — upload to Google Play Console when you're ready to publish

Full Play Store submission checklist (icons, signing keystore, privacy policy, etc.) is in `DEPLOYMENT.md`.

---

## Backend environment variables (`backend/.env`)

Copy `backend/.env.example` to `backend/.env` (or paste the same values into
your hosting platform's environment variable dashboard) and fill in:

- `SECRET_KEY` — long random string (`openssl rand -hex 32`)
- `DATABASE_URL` — Postgres connection string in production
- `AI_API_KEY` / `AI_API_BASE_URL` / `AI_MODEL` — your LLM provider credentials
- `SEARCH_API_KEY` — optional, enables the AI agent's web_search tool
- `ALLOWED_ORIGINS` — your real domain(s) in production, not `*`

## API surface (auto-documented at `/docs` once deployed)

- `POST /api/auth/register`, `/api/auth/login`, `GET /api/auth/me`
- `POST /api/chat` — streaming text chat
- `GET /api/chat/conversations`, `GET /api/chat/conversations/{id}/messages`
- `PATCH /api/settings`
- `GET/POST/DELETE /api/memories`
- `POST /api/images/understand`, `POST /api/images/generate`
- `POST /api/files/analyze`, `POST /api/files/email`
- `POST /api/agent/chat`, `GET/DELETE /api/agent/reminders`

## Security notes before going fully public

- Replace `SECRET_KEY` with a long random value.
- Serve everything over HTTPS (the included `nginx.conf` + Let's Encrypt handles this).
- Set `ALLOWED_ORIGINS` to your real domain(s).
- Rate limiting (`RateLimitMiddleware`) is on by default — tune `RATE_LIMIT_PER_MINUTE` in `.env` to your budget.
- Review `DEPLOYMENT.md` for the full production checklist.
