# Production Deployment & Play Store Checklist (Phase 7)

## 1. Deploy the backend

**Option A — single server (simplest, works fine at small scale):**
1. Get a small VPS (e.g. AWS EC2 `t3.small`, or any Ubuntu box).
2. Install Docker + Docker Compose.
3. Copy the `backend/`, `nginx/`, and `docker-compose.prod.yml` folders to the server.
4. Point a domain's DNS `A` record at the server's IP.
5. Get a free TLS certificate: `certbot certonly --standalone -d your-domain.com`.
6. Fill in `backend/.env` with production values (strong `SECRET_KEY`, real `AI_API_KEY`, etc.)
7. Set `DB_PASSWORD` as an environment variable, then run:
   ```bash
   docker compose -f docker-compose.prod.yml up -d --build
   ```
8. Confirm `https://your-domain.com/health` returns `{"status": "ok"}`.

**Option B — managed AWS services (more scalable):**
- Backend container → AWS ECS (Fargate)
- Database → AWS RDS (PostgreSQL)
- Cache → AWS ElastiCache (Redis)
- Put everything behind an Application Load Balancer with an ACM TLS certificate.

## 2. Point the app at your production backend

In `.github/workflows/build_android.yml`, set a repository variable:
- Repo → Settings → Secrets and variables → Actions → Variables
- Add `API_BASE_URL` = `https://your-domain.com`

Every future build will bake in your real backend URL automatically.

## 3. Get your APK/AAB (no PC required)

1. Push this project to a new GitHub repository (GitHub mobile app → "+" → New repository → upload/commit files, or use GitHub's in-browser file upload from your phone's browser).
2. Go to the repo's **Actions** tab → "Build Android App" → **Run workflow**.
3. Wait a few minutes. Open the completed run → **Artifacts** → download:
   - `jarvis-ai-apk` → install directly on your phone for testing (enable "Install unknown apps" for your browser/file manager)
   - `jarvis-ai-aab` → upload this one to Google Play Console

## 4. Before submitting to Google Play

- [ ] Replace the placeholder icon/splash in `frontend/assets/icon/` with real 1024×1024 branding, then re-run `flutter pub run flutter_launcher_icons` and `flutter pub run flutter_native_splash:create` as part of your build (or add these as extra CI steps).
- [ ] Set a unique `applicationId` in `android/app/build.gradle` (e.g. `com.yourcompany.jarvisai`) — generated fresh each build, so set this via a small patch step in CI once you're ready to publish, or generate the android/ folder once and commit it instead of regenerating every time.
- [ ] Generate a real signing keystore (`keytool -genkey -v -keystore release.keystore ...`) and configure signing in `android/app/build.gradle` — required for Play Store AAB uploads. Store the keystore as a GitHub Actions secret, not in the repo.
- [ ] Fill out the Play Console listing: screenshots, privacy policy URL (required — you're collecting chat data), content rating questionnaire, target audience.
- [ ] Test the release APK on a real device before uploading the AAB.
- [ ] Set `ENV=production` and `DEBUG=false` in the backend `.env`.
- [ ] Set `ALLOWED_ORIGINS` to your real domain(s), not `*`.
- [ ] Confirm rate limiting (`RateLimitMiddleware`) is active and Redis is reachable.

## 5. Post-launch

- Monitor backend logs and error rates.
- Watch AI API usage/cost — the rate limiter caps abuse, but keep an eye on your provider's billing dashboard.
- Iterate: Play Store lets you push app updates the same way (new AAB), and backend changes deploy independently since client and server are decoupled.
