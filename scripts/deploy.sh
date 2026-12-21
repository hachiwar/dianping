#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
exec 9>.deploy.lock
flock -n 9 || { echo "Another deployment is running" >&2; exit 1; }
export APP_REVISION="${1:-$(git rev-parse HEAD)}"
[[ "$APP_REVISION" =~ ^[a-f0-9]{40}$ ]] || { echo "Expected a full Git revision" >&2; exit 1; }
[[ "$(git rev-parse HEAD)" == "$APP_REVISION" ]] || { echo "HEAD does not match the requested revision" >&2; exit 1; }
[[ -z "$(git status --porcelain --untracked-files=all)" ]] || { echo "Commit source changes before deploying a release revision" >&2; exit 1; }
mode="${2:-production}"
case "$mode" in
    production) compose=(docker compose -f docker-compose.yml -f docker-compose.production.yml) ;;
    local) compose=(docker compose) ;;
    *) echo "Expected deployment mode production or local" >&2; exit 1 ;;
esac
"${compose[@]}" config --quiet
"${compose[@]}" build
start_services() {
    if ! "${compose[@]}" up --no-deps --detach --wait --wait-timeout 300 "$@"; then
        "${compose[@]}" ps
        "${compose[@]}" logs --tail 80 "$@"
        exit 1
    fi
}
verify_revision() {
    local service="$1"
    local actual
    actual=$("${compose[@]}" exec -T "$service" wget -q -O - http://localhost:8080/actuator/info)
    [[ "$actual" == *"\"revision\":\"$APP_REVISION\""* ]] || {
        echo "Revision verification failed for $service" >&2
        exit 1
    }
}
start_services mysql redis rabbitmq
for service in backend-1 backend-2; do
    start_services "$service"
    verify_revision "$service"
done
start_services nginx
if [[ "$mode" == production ]]; then
    start_services caddy
fi
"${compose[@]}" exec -T nginx wget -q -O - http://127.0.0.1/actuator/health
if [[ "$mode" == production ]]; then
    ready=false
    for attempt in {1..30}; do
        if "${compose[@]}" exec -T caddy sh -c 'wget -q -O - "https://$PUBLIC_DOMAIN/actuator/health"'; then
            ready=true
            break
        fi
        sleep 5
    done
    [[ "$ready" == true ]] || { echo "Public HTTPS health check failed" >&2; exit 1; }
fi
"${compose[@]}" ps
