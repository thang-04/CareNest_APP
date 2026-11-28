#!/usr/bin/env bash
# Cài theme đăng nhập của App vào Keycloak đang chạy trong Docker, chỉ cho client carenest-mobile.
# Dùng:      keycloak-theme/install.sh <tên-container>
# Hoàn tác:  keycloak-theme/install.sh <tên-container> --undo
# Tạo lại container thì phải chạy lại.
set -euo pipefail
export MSYS_NO_PATHCONV=1

container="${1:?Thiếu tên container Keycloak}"
cd "$(dirname "$0")"
theme=carenest-app
[ "${2:-}" = "--undo" ] && theme=""

if [ -n "$theme" ]; then
  stage="$(mktemp -d)"
  trap 'rm -rf "$stage"' EXIT
  cp -r carenest-app "$stage/"
  res="$stage/carenest-app/login/resources"
  mkdir -p "$res/img" "$res/fonts"
  cp ../assets/image/Logo.jpg "$res/img/logo.jpg"
  cp ../assets/fonts/BeVietnamPro-{Regular,SemiBold,Bold}.ttf "$res/fonts/"
  src="$stage/carenest-app"
  command -v cygpath >/dev/null && src="$(cygpath -w "$src")"
  docker cp "$src" "$container:/opt/keycloak/themes/"
fi

# Tài khoản admin lấy từ biến môi trường có sẵn trong container, không in ra
docker exec -e THEME="$theme" "$container" sh -c '
  set -e
  kc=/opt/keycloak/bin/kcadm.sh
  cfg=/tmp/kcadm-theme.config
  trap "rm -f $cfg" EXIT
  $kc config credentials --config $cfg --server http://localhost:8080 --realm master \
    --user "$KC_BOOTSTRAP_ADMIN_USERNAME" --password "$KC_BOOTSTRAP_ADMIN_PASSWORD" >/dev/null
  id=$($kc get clients --config $cfg -r carenest -q clientId=carenest-mobile --fields id --format csv --noquotes)
  $kc update clients/$id --config $cfg -r carenest -s "attributes.login_theme=$THEME"
'
echo "login_theme của carenest-mobile: ${theme:-mặc định}"
