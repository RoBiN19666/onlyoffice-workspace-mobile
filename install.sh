#!/usr/bin/env bash
#
# Mobile adaptation layer for ONLYOFFICE Workspace.
# Installs static files and one nginx include.  Nothing in WebStudio, its
# database, systemd units or the existing nginx includes is modified.
#
set -euo pipefail

WEB_DIR="/var/www/onlyoffice/portal-mobile"
NGINX_INCLUDE="/etc/nginx/includes/onlyoffice-communityserver-97-mobile.conf"
PORTAL_DIR="/var/www/onlyoffice/WebStudio"

die() { echo "error: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run as root (sudo ./install.sh)"
[ -d "$PORTAL_DIR" ] || die "ONLYOFFICE portal not found at $PORTAL_DIR"
command -v nginx >/dev/null || die "nginx is required"
command -v curl >/dev/null || die "curl is required"
nginx -V 2>&1 | grep -q -- '--with-http_sub_module' || die "nginx is built without http_sub_module"
[ -d /etc/nginx/includes ] || die "/etc/nginx/includes not found"

echo "==> installing static files"
install -d -m 755 "$WEB_DIR"
install -m 644 "$(dirname "$0")/portal-mobile.css" "$WEB_DIR/portal-mobile.css"
install -m 644 "$(dirname "$0")/portal-mobile.js" "$WEB_DIR/portal-mobile.js"
# Windows editors may add a BOM; nginx and browsers handle it poorly.
for f in "$WEB_DIR/portal-mobile.css" "$WEB_DIR/portal-mobile.js"; do
  sed -i '1s/^\xEF\xBB\xBF//' "$f"
done

echo "==> configuring nginx"
install -m 644 "$(dirname "$0")/nginx/onlyoffice-communityserver-97-mobile.conf" "$NGINX_INCLUDE"
sed -i '1s/^\xEF\xBB\xBF//' "$NGINX_INCLUDE"
nginx -t
systemctl reload nginx

echo "==> checking assets"
for name in portal-mobile.css portal-mobile.js; do
  code="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1/portal-mobile/$name" || true)"
  case "$code" in
    200|301|302) echo "    /portal-mobile/$name -> $code" ;;
    *) echo "    warning: could not verify /portal-mobile/$name locally (HTTP ${code:-none}); check it in the browser" >&2 ;;
  esac
done

cat <<'EOF'

Installed.

The layer is active on touch screens up to 1023 CSS px.  Desktop browsers
receive the same HTML, but the stylesheet's media query does not apply and
the script does nothing.

Reload the portal on the phone with Ctrl+F5 (or close the tab and reopen it).
Rollback: sudo ./uninstall.sh
EOF
