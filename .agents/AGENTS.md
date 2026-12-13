# Rules for Lightning-Fast Execution & Resource Optimization

- **Minimal Context & Narrow Reads**: Never read full files. Jump directly to exact lines using the **Architecture Map** below or `backend\.venv\Scripts\python.exe scripts\fast_index.py search "<symbol>" <dir>` (<100ms), then read only 15–40 lines.
- **Parallel Tool Batching**: Always batch independent `read_file`, `edit_file`, and `run_command` calls in parallel in a single turn to eliminate sequential latency.
- **Fast Local Verification**: Always set `$env:USE_LOCAL_DB="true"` when running local `manage.py check` or `Client()` tests so Django uses local PostgreSQL in ~0.3s instead of waiting on remote WAN handshakes (unless explicitly testing Neon).
- **Output Capping**: Cap CLI output (`Select-Object -First 40` / `[:300]`) so large dumps never slow down context processing.
- **No Unused Files**: Ask the user to close unused editor tabs so their metadata payload stays tiny.
- **No Web Searches**: Rely on local code and direct config unless explicitly requested.
- **Ultra-concise Responses**: Short, direct Arabic answers with clickable file links.

# Bookmark & Current Golden State (`checkpoint-official-v1`)

- **App Name**: Nishan App (`نيشان`) — Package ID: **`com.nishan.official`** (v1.0.12+12)
- **Live Production Stack**:
  - **Domain & Web/API Host**: **`https://nishan-app.site`** on Render (`render.yaml` + `backend/build.sh`, monitored by UptimeRobot `/api/health`).
  - **Production Database**: Neon Lakebase PostgreSQL (`tiny-moon-55888852`, branch `production`, credentials in gitignored `.env.local`).
  - **Static Files**: `django.contrib.staticfiles` MUST stay before `cloudinary_storage` in `INSTALLED_APPS` + `WHITENOISE_USE_FINDERS = True` (serves all 629 static assets).
- **Pre-Indexed Architecture Map (Jump Directly — Do Not Crawl)**:
  - **Django Settings & URLs**: `backend/nishan_project/settings.py`, `backend/nishan_project/urls.py`, `backend/nishan_project/middleware.py`
  - **Public Website & Unified Checker Views**: `backend/dashboard/views.py` (`landing_page`, `about_page`, `privacy_page`, `terms_page`, `game_checker_hub_view`, `game_lookup_api`)
  - **Public Website Templates**: `backend/dashboard/templates/dashboard/public_base.html`, `landing.html`, `game_checker_hub.html` (Unified 10-app checker: Free Fire full skins/wishlist/passes/stats, PUBG, TikTok, Roblox, Genshin, Minecraft, Steam, Xbox, CoC, Brawl), `public_about.html`, `public_privacy.html`, `public_terms.html`
  - **Core Backend Services**:
    - `backend/api/services/mega_center_service.py` & `topup_service.py` & `background_tasks.py` (Automated top-ups, live status sync, instant refund on failure)
    - `backend/api/services/free_fire_check_service.py` (Live Garena master clusters `BD`/`NA`/`IND` + rank/skins/wishlist/stats parser)
    - `backend/api/services/multi_game_check_service.py` (Unified 10-game/app profile lookup engine)
    - `backend/api/services/auth_service.py` (`nst-` HMAC-SHA256 signed tokens + OTP via Brevo) & `rewards_service.py`
  - **Flutter App (`frontend/lib/`)**:
    - `main.dart`, `services/api_service.dart` (`https://nishan-app.site/api`), `utils/ad_helper.dart`, `utils/vpn_checker.dart`, `widgets/topup_receipt_dialog.dart`
    - Android signing & package: `frontend/android/app/build.gradle.kts` (`com.nishan.official`), `frontend/android/key.properties`
