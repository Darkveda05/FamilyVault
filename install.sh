#!/usr/bin/env bash
# FamilyVault installer: downloads the latest FamilyVault release from the FamilyVault update
# server, checks its signature, then installs it with FamilyVault's own installer. Needs Linux
# with Docker (Compose v2), curl and tar. Options other than these go to that installer.
set -euo pipefail
USAGE='Usage: sudo bash install.sh --url https://vault.example.com [--code CODE] [--dir /opt/familyvault-app]'
SERVER="${FV_UPDATE_SERVER_URL:-https://familylic.darkveda.com}"
KEY="${FV_RELEASE_PUBLIC_KEY:-2jcjQMHstrbL8WvxPeOUGCjjEA58X5G/fuoHNilvKsY=}"
PHP_IMAGE=dunglas/frankenphp:1-php8.4
DIR=/opt/familyvault-app URL="" CODE="" CRED="" TMP="" MADE="" HANDOVER="" args=()

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
info() { printf '==> %s\n' "$*"; }
while [[ $# -gt 0 ]]; do
  case "$1" in
    --url|--code|--dir) [[ $# -ge 2 ]] || die "$1 needs a value. $USAGE" ;;&
    --url) URL="$2"; args+=(--url "$2"); shift 2 ;;
    --code) CODE="$2"; shift 2 ;;
    --dir) DIR="${2%/}"; shift 2 ;;
    --standalone|--update-server|--release-key) die "$1 is not available here: this installer keeps FamilyVault connected to its update server." ;;
    -h|--help) echo "$USAGE"; exit 0 ;;
    *) args+=("$1"); shift ;;
  esac
done
[[ "$URL" =~ ^https?://[A-Za-z0-9.-]+(:[0-9]{1,5})?/?$ ]] || die "Give the address FamilyVault will be used at. $USAGE"
[[ "$SERVER" =~ ^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?$ || ( "${FV_UPDATE_ALLOW_HTTP:-}" == 1 && "$SERVER" =~ ^http://[A-Za-z0-9.-]+(:[0-9]{1,5})?$ ) ]] \
  || die "The update server address is not valid."
[[ "$KEY" =~ ^[A-Za-z0-9+/]{43}=$ ]] || die "The release key is not valid."
[[ -z "$CODE" || "$CODE" =~ ^fvreg_[0-9a-f]{40}$ ]] || die "That registration code is not valid."
[[ "$DIR" == /?* ]] || die "--dir needs an absolute path."
for c in curl tar sha256sum docker; do command -v "$c" >/dev/null || die "$c is needed: install it first."; done
docker compose version >/dev/null 2>&1 || die "Docker with Compose v2 is needed, and permission to use it (run with sudo)."
if [[ -e "$DIR" ]]; then
  [[ -d "$DIR" && -z "$(ls -A "$DIR")" ]] || die "$DIR is not empty: FamilyVault is installed there already (update it on Administration > Software updates)."
else
  mkdir -p "$DIR" 2>/dev/null || die "Cannot create $DIR: run with sudo."; MADE=1
fi
[[ -w "$DIR" ]] || die "Cannot write to $DIR: run with sudo."

# The registration made for the download is revoked again unless FamilyVault took it over:
# its installer removes the hand-over file once it has (D-059).
cleanup() {
  if [[ -n "$CRED" && ( -z "$HANDOVER" || -e "$HANDOVER" ) ]]; then api POST installations/revoke --data '' >/dev/null 2>&1 || true; fi
  if [[ -n "$TMP" ]]; then rm -rf "$TMP"; fi
  if [[ -n "$MADE" ]]; then rmdir "$DIR" 2>/dev/null || true; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM
TMP="$(mktemp -d)"
api() { # api METHOD PATH [CURL OPTIONS]: an update server call; the credential stays out of the process list.
  local m="$1" p="$2"; shift 2
  printf 'header = "Authorization: Bearer %s"\n' "$CRED" \
    | curl -fsS --max-time 900 --config - -X "$m" -H 'Accept: application/json' "$@" "$SERVER/api/updates/v1/$p"
}
field() { sed -n "s/.*\"$1\": *\"\\($2\\)\".*/\\1/p" <<<"$3"; }

info "Connecting to the FamilyVault update server ${SERVER#*://}..."
host="${URL#*://}"; host="${host%%[:/]*}"
uuid="$(cat /proc/sys/kernel/random/uuid)"
out="$(curl -sS --max-time 60 -w '\n%{http_code}' -H 'Accept: application/json' -H 'Content-Type: application/json' \
  --data "{\"installation_uuid\":\"$uuid\",\"name\":\"$host\"${CODE:+,\"token\":\"$CODE\"}}" \
  "$SERVER/api/updates/v1/installations/register")" || die "Could not reach $SERVER."
code="${out##*$'\n'}" body="${out%$'\n'*}"
[[ "$code" == 201 ]] || die "The update server did not accept this installation (HTTP $code): $(field message '[^"]*' "$body")"
CRED="$(field credential 'fvi_[0-9a-z]\{26\}\.[0-9a-f]\{64\}' "$body")"
ID="$(field installation_id '[0-9a-z]\{26\}' "$body")"
CHANNEL="$(field channel '[a-z]\{1,20\}' "$body")"
[[ -n "$CRED" && -n "$ID" ]] || die "Unexpected answer from the update server."

info "Checking the latest release..."
api GET manifest >"$TMP/latest.json" || die "Could not get the release information."
docker image inspect "$PHP_IMAGE" >/dev/null 2>&1 || docker pull -q "$PHP_IMAGE" >/dev/null || die "Could not download $PHP_IMAGE."
# The release manifest must carry a valid Ed25519 signature by the FamilyVault release key.
VERIFY="$(cat <<'PHP'
$in = json_decode(stream_get_contents(STDIN), true);
$l = is_array($in) ? ($in["latest"] ?? null) : null;
if (! is_array($l)) { fwrite(STDERR, "The update server offers no release.\n"); exit(2); }
$key = base64_decode((string) getenv("FV_KEY"), true);
$sig = base64_decode((string) ($l["signature"] ?? ""), true);
$man = (string) ($l["manifest"] ?? "");
if (strlen((string) $key) !== SODIUM_CRYPTO_SIGN_PUBLICKEYBYTES || strlen((string) $sig) !== SODIUM_CRYPTO_SIGN_BYTES
    || ! sodium_crypto_sign_verify_detached($sig, "familyvault-release-v1\n".$man, $key)) {
    fwrite(STDERR, "The release signature does not match the FamilyVault release key.\n"); exit(3);
}
$m = json_decode($man, true); $v = (string) ($m["version"] ?? ""); $p = $m["package"] ?? [];
if (($m["app"] ?? "") !== "FamilyVault" || ! preg_match("/^\d{1,4}\.\d{1,4}\.\d{1,4}$/D", $v) || $v !== ($l["version"] ?? "")
    || ($p["name"] ?? "") !== "familyvault-$v.tar.gz" || ! preg_match("/^[0-9a-f]{64}$/D", (string) ($p["sha256"] ?? ""))) {
    fwrite(STDERR, "The release description is not valid.\n"); exit(4);
}
echo $v, " ", $p["sha256"], "\n";
PHP
)"
res="$(docker run --rm -i --network none --read-only --cap-drop ALL --security-opt no-new-privileges --user 65534:65534 \
  -e FV_KEY="$KEY" --entrypoint php "$PHP_IMAGE" -d display_errors=stderr -r "$VERIFY" <"$TMP/latest.json")" \
  || die "The release could not be verified: nothing was installed."
read -r VERSION SHA <<<"$res"
[[ "$VERSION" =~ ^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$ && "$SHA" =~ ^[0-9a-f]{64}$ ]] || die "The release could not be verified."

info "Downloading FamilyVault $VERSION..."
api GET "releases/$VERSION/download" -o "$TMP/package.tar.gz" || die "The download failed."
[[ "$(sha256sum "$TMP/package.tar.gz" | cut -d' ' -f1)" == "$SHA" ]] || die "The download does not match the signed release: nothing was installed."
list="$(tar -tzf "$TMP/package.tar.gz")" || die "The package cannot be read."
if grep -qvE "^familyvault-${VERSION//./\\.}(/|$)" <<<"$list" || grep -qE '(^|/)\.\.(/|$)' <<<"$list"; then
  die "The package holds unexpected paths: nothing was installed."
fi
mkdir "$TMP/x" && tar -xzf "$TMP/package.tar.gz" -C "$TMP/x" --no-same-owner
[[ "$(tr -d '[:space:]' <"$TMP/x/familyvault-$VERSION/VERSION")" == "$VERSION" ]] || die "The package is not FamilyVault $VERSION."
if [[ "${FV_INSTALLER_CHECK_ONLY:-}" == 1 ]]; then info "FamilyVault $VERSION downloaded and verified; nothing was installed (check only)."; exit 0; fi

rmdir "$DIR" && mv "$TMP/x/familyvault-$VERSION" "$DIR" && MADE=""
# Hand the registration over to FamilyVault's own installer (releases from 1.3.2 take it).
if grep -q FV_UPDATE_ADOPT_FILE "$DIR/scripts/install.sh"; then
  HANDOVER="$TMP/handover.json"
  (umask 077; printf '{"url":"%s","installation_uuid":"%s","installation_id":"%s","credential":"%s","channel":"%s","with_code":%s}\n' \
    "$SERVER" "$uuid" "$ID" "$CRED" "${CHANNEL:-stable}" "$([[ -n "$CODE" ]] && echo true || echo false)" >"$HANDOVER")
  export FV_UPDATE_ADOPT_FILE="$HANDOVER"
fi
info "Installing FamilyVault $VERSION in $DIR..."
rc=0
(cd "$DIR" && bash scripts/install.sh "${args[@]}" --update-server "$SERVER" --release-key "$KEY") || rc=$?
if [[ "$rc" != 0 ]]; then
  printf 'ERROR: The installation did not finish. FamilyVault %s is in %s: after fixing the problem above, run sudo %s/scripts/install.sh --url %s again.\n' "$VERSION" "$DIR" "$DIR" "$URL" >&2
fi
exit "$rc"
