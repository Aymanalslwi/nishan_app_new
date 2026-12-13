---
name: lightning-dev
description: Enforces sub-second codebase navigation, parallel tool execution, and local-DB test acceleration for Nishan App tasks. Use when performing rapid code edits, debugging, or verification in Nishan App.
---

# Lightning-Speed Execution Playbook

Follow these GitHub-proven AI-agent acceleration rules to complete tasks in minimal turns and minimal latency:

## 1. Zero-Crawl Codebase Navigation (<100ms)
1. **Check `.agents/AGENTS.md` Structural Map First**: Most backend & frontend entry points are pre-indexed there. Jump directly to `read_file` with narrow `StartLine`..`EndLine` (15–40 lines).
2. **Scoped Instant Search (`scripts/fast_index.py`)**: Never scan directories recursively with slow PowerShell `Get-ChildItem -Recurse`. Instead run:
   - Exact line lookup: `backend\.venv\Scripts\python.exe scripts\fast_index.py search "<SymbolOrText>" backend` (or `frontend/lib`)
   - All URL routes: `backend\.venv\Scripts\python.exe scripts\fast_index.py routes`
   - Module symbols: `backend\.venv\Scripts\python.exe scripts\fast_index.py symbols backend/api/services`

## 2. Aggressive Parallel Batching
- Combine all independent reads, searches, or file edits into **one parallel tool-call batch** per turn instead of sequential round-trips.
- Cap command outputs (e.g., `| Select-Object -First 40`) so large logs never bloat token context.

## 3. Instant Local Django Verification (0.3s vs 10s WAN)
- By default `.env.local` points to remote Neon PostgreSQL in Frankfurt.
- For all local `manage.py check` and Django `Client()` tests that do not specifically require querying live Neon data, prefix commands with:
  ```powershell
  $env:USE_LOCAL_DB="true"; backend\.venv\Scripts\python.exe backend\manage.py check
  ```
  This avoids transatlantic SSL DB handshakes and cuts command time by **10x**.

