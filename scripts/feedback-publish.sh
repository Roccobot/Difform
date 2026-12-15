#!/bin/bash
# Publish the DF of Difform from the Mac, without GitHub Actions.
#
# It runs the checks of the `check` job of .github/workflows/feedback-cloud.yml on this machine,
# then deploys the Worker with the Mac's Wrangler (its OAuth sign-in, no token in the repo)
# and checks the page online. The Worker keeps the secrets it has: a deploy does not touch them.
# What needs the GitHub and Supabase keys (the preflights, release-check.mjs with its temporary
# candidate, a secret to add or change) stays in the workflow, started by hand.
#
# Use, from the root of the repo, after the push of the commit to publish:
#   scripts/feedback-publish.sh            checks, then publishes the DF
#   scripts/feedback-publish.sh --check    checks only
#
# Needs: Node with npm, Python 3 with Playwright (FEEDBACK_PYTHON, by default
# ~/.venvs/df-playwright/bin/python) and Chromium in the Playwright cache, Wrangler signed in
# (`cloud/feedback/node_modules/.bin/wrangler login`), the hub cloned next to this repo.
#
# Author: Rocco Casadei, a.k.a. Roccobot
set -euo pipefail
cd "$(dirname "$0")/.."

only_check=false
case "${1:-}" in
  '') ;;
  --check) only_check=true ;;
  *) echo "Uso: scripts/feedback-publish.sh [--check]" >&2; exit 2 ;;
esac

PY="${FEEDBACK_PYTHON:-$HOME/.venvs/df-playwright/bin/python}"
WRANGLER=cloud/feedback/node_modules/.bin/wrangler
export WRANGLER_SEND_METRICS=false
fail() { echo "❌ $*" >&2; exit 1; }
step() { echo; echo "▶ $*"; }

[ -x "$PY" ] || fail "Python con Playwright non trovato in $PY: python3 -m venv ~/.venvs/df-playwright && ~/.venvs/df-playwright/bin/pip install playwright"
[ -d ../roccobot.github.io/.memo/scripts ] || fail "L'hub (roccobot.github.io) deve essere clonato accanto a questo repo."

# What goes online is the commit on GitHub: a clean tree, aligned with origin/main.
step "Allineamento con GitHub"
git fetch -q origin main
[ -z "$(git status --porcelain -- cloud/feedback publish docs scripts)" ] || fail "Ci sono modifiche non committate nelle fonti del DF."
read -r behind ahead < <(git rev-list --left-right --count origin/main...HEAD)
[ "$behind" = 0 ] || fail "Il clone è indietro di $behind commit: allinealo prima."
$only_check || [ "$ahead" = 0 ] || fail "Ci sono $ahead commit non pushati: pubblica il commit su GitHub prima del DF."
echo "Commit $(git rev-parse --short HEAD), allineato."

# The code every DF shares has one source, .memo/df/ of the hub (Matrice): a copy that drifted
# from it is not published.
step "Codice comune dei DF uguale alla fonte unica dell'hub"
python3 ../roccobot.github.io/.memo/scripts/dfsync.py check Difform || fail "Il codice comune dei DF è diverso dalla fonte dell'hub (riallinea anche l'hub con GitHub)."

step "Strumenti bloccati dal lockfile"
npm ci --silent --prefix cloud/feedback

step "Accesso e archivio privato"
node cloud/feedback/worker-test.mjs
node cloud/feedback/supabase-sql-test.mjs
node cloud/feedback/supabase-test.mjs
node cloud/feedback/feedback-transfer-test.mjs
node scripts/feedback-read-test.mjs

step "Due dispositivi sul Worker locale con Supabase e PostgreSQL"
for port in 8787 8790; do
  ! lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null || fail "La porta $port è già occupata: chiudi il programma che la usa."
done
logs=$(mktemp -d)
node cloud/feedback/supabase-test-server.mjs 8790 > "$logs/postgres.log" 2>&1 &
postgres_pid=$!
"$WRANGLER" dev --config cloud/feedback/wrangler.toml --local --port 8787 --var OWNER_ID:0 --var SUPABASE_URL:http://127.0.0.1:8790 --var SUPABASE_SECRET_KEY:development-supabase-test-key --var GITHUB_CLIENT_ID:local-test-id --var GITHUB_CLIENT_SECRET:local-test-secret --var SESSION_SECRET:development-test-secret > "$logs/worker.log" 2>&1 &
worker_pid=$!
trap 'kill "$worker_pid" "$postgres_pid" 2>/dev/null || true; rm -rf "$logs"' EXIT
ready=false
for _ in $(seq 1 60); do
  if curl --fail --silent http://127.0.0.1:8790/storage/v1/bucket/difform-feedback -H 'apikey: development-supabase-test-key' > /dev/null &&
     curl --fail --silent http://127.0.0.1:8787/feedback-cloud-config.js > /dev/null; then ready=true; break; fi
  sleep 1
done
$ready || { tail -20 "$logs/worker.log" >&2; fail "Il Worker locale non è partito."; }
"$PY" scripts/feedback-cloud-check.py
FEEDBACK_RELEASE_SESSION=development-test-secret "$PY" scripts/feedback-release-check.py http://127.0.0.1:8787/feedback
kill "$worker_pid" "$postgres_pid" 2>/dev/null || true

step "Pagina generata dalle fonti e controllata"
python3 scripts/feedback-build.py --check
"$PY" scripts/feedback-check.py publish/feedback.html

if $only_check; then
  echo; echo "✅ Controlli superati. Niente pubblicato (--check)."
  exit 0
fi

"$WRANGLER" whoami 2>/dev/null | grep -q "logged in" || fail "Wrangler non ha l'accesso: lancia $WRANGLER login."

step "Pubblicazione del DF di Difform"
"$WRANGLER" deploy --config cloud/feedback/wrangler.toml
url=$(node cloud/feedback/publish-check.mjs)

echo
echo "✅ DF pubblicato dal commit $(git rev-parse --short HEAD): $url"
