#!/usr/bin/env bash
set -euo pipefail

revision="${1:?revision required}"
[[ "$revision" =~ ^[0-9a-f]{40}$ ]] || { echo 'Invalid revision' >&2; exit 2; }
app_dir=/data/thangnd/CAPSTONE/CareNest_APP-dev
caddy_dir=/data/thangnd/CAPSTONE/caddy
stage="$app_dir/.incoming/site-$revision"
site="$app_dir/site"
caddy_stage="$caddy_dir/app-dev.caddy.$revision.new"
caddy_live="$caddy_dir/app-dev.caddy"
compose_stage="$app_dir/.incoming/compose.dev.yaml.$revision"
nginx_stage="$app_dir/.incoming/nginx.conf.$revision"

test -f "$stage/index.html"
test -f "$stage/manifest.json"
test "$(cat "$stage/deploy-revision.txt")" = "$revision"
test -f "$caddy_stage"
test -f "$compose_stage"
test -f "$nginx_stage"
cd "$app_dir"
docker compose --project-directory "$app_dir" -f "$compose_stage" config --quiet
mkdir -p .rollback
backup_dir="$(mktemp -d "$app_dir/.rollback/revision-$revision-XXXXXX")"
backup="$backup_dir/site"
compose_backup="$backup_dir/compose.dev.yaml"
nginx_backup="$backup_dir/nginx.conf"
caddy_backup="$backup_dir/app-dev.caddy"

had_site=false
had_compose=false
had_nginx=false
had_caddy=false
site_applied=false
compose_applied=false
nginx_applied=false
caddy_applied=false

rollback() {
    trap - ERR
    set +e
    if [ "$site_applied" = true ] && [ -d "$site" ]; then mv "$site" "$backup_dir/failed-site"; fi
    if [ "$had_site" = true ] && [ -d "$backup" ]; then mv "$backup" "$site"; fi
    if [ "$compose_applied" = true ] && [ -f compose.dev.yaml ]; then mv compose.dev.yaml "$backup_dir/failed-compose"; fi
    if [ "$had_compose" = true ] && [ -f "$compose_backup" ]; then mv "$compose_backup" compose.dev.yaml; fi
    if [ "$nginx_applied" = true ] && [ -f deploy/nginx.conf ]; then mv deploy/nginx.conf "$backup_dir/failed-nginx"; fi
    if [ "$had_nginx" = true ] && [ -f "$nginx_backup" ]; then mv "$nginx_backup" deploy/nginx.conf; fi
    if [ "$had_compose" = true ] && [ "$had_site" = true ]; then
        docker compose -f compose.dev.yaml up -d --no-build --force-recreate || true
    fi
    if [ "$caddy_applied" = true ] && [ -f "$caddy_live" ]; then mv "$caddy_live" "$backup_dir/failed-app-dev.caddy"; fi
    if [ "$had_caddy" = true ] && [ "$caddy_applied" = true ]; then mv "$caddy_backup" "$caddy_live"; fi
    sudo -n systemctl reload caddy || true
    exit 1
}
trap rollback ERR

if [ -f compose.dev.yaml ]; then
    mv compose.dev.yaml "$compose_backup"
    had_compose=true
fi
mv "$compose_stage" compose.dev.yaml
compose_applied=true
if [ -f deploy/nginx.conf ]; then
    mv deploy/nginx.conf "$nginx_backup"
    had_nginx=true
fi
mv "$nginx_stage" deploy/nginx.conf
nginx_applied=true
if [ -d "$site" ]; then
    mv "$site" "$backup"
    had_site=true
fi
mv "$stage" "$site"
site_applied=true

docker compose -f compose.dev.yaml up -d --no-build --force-recreate
if ! served_revision="$(curl --fail --silent --show-error --retry 10 --retry-delay 1 --retry-all-errors \
    http://127.0.0.1:18302/deploy-revision.txt)"; then
    docker compose -f compose.dev.yaml ps || true
    docker logs --tail 80 carenest-app-dev || true
    false
fi
test "$served_revision" = "$revision"
if [ -f "$caddy_live" ]; then
    cp "$caddy_live" "$caddy_backup"
    had_caddy=true
fi
mv "$caddy_stage" "$caddy_live"
caddy_applied=true
sudo -n systemctl reload caddy
if ! public_revision="$(curl --fail --silent --show-error --retry 10 --retry-delay 6 --retry-all-errors \
    https://app-dev.carenest.edu.vn/deploy-revision.txt)"; then
    systemctl is-active caddy || true
    journalctl -u caddy -n 80 --no-pager || true
    false
fi
test "$public_revision" = "$revision"
trap - ERR
echo 'APP_DEV_DEPLOY_OK'
