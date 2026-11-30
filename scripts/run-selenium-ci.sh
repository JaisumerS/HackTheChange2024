#!/bin/bash
set -euo pipefail

# The existing Next.js app uses output: standalone.
mkdir -p .next/standalone/.next/static .next/standalone/public
cp -a .next/static/. .next/standalone/.next/static/
cp -a public/. .next/standalone/public/

PORT=3000 HOSTNAME=127.0.0.1 NEXTAUTH_URL=http://127.0.0.1:3000 \
  DOTENV_CONFIG_PATH="$RUNTIME_ENV_FILE" \
  node -r dotenv/config .next/standalone/server.js >selenium-app.log 2>&1 &
APP_PID=$!
trap 'kill "$APP_PID" 2>/dev/null || true' EXIT

for _ in $(seq 1 45); do
  if curl -fsS http://127.0.0.1:3000/ >/dev/null; then
    break
  fi
  if ! kill -0 "$APP_PID" 2>/dev/null; then
    cat selenium-app.log
    exit 1
  fi
  sleep 2
done
curl -fsS http://127.0.0.1:3000/ >/dev/null || { cat selenium-app.log; exit 1; }

export BASE_URL=http://127.0.0.1:3000
export CI=1
set +e
python -m unittest -v tests.test_empowernest 2>&1 | tee selenium-results.txt
result=${PIPESTATUS[0]}
set -e
exit "$result"
