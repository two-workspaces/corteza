#!/bin/bash
# Railway launcher for Corteza: checks the variables, waits for Postgres, closes sign-up and
# creates the owner on the first boot, and only then starts Corteza on the public port. On a
# fresh Corteza sign-up is open and the first account becomes the super administrator.
set -u
log() { echo "railway: $*"; }

NOTICE=/tmp/railway-notice.txt
notice_pid=""
child=""
stop() {
  [ -n "$notice_pid" ] && kill "$notice_pid" 2>/dev/null
  if [ -n "$child" ]; then kill -TERM "$child" 2>/dev/null; wait "$child"; fi
  exit 0
}
trap stop TERM INT

[[ "${PORT:-}" =~ ^[0-9]{2,5}$ ]] && [ "$PORT" -ge 1024 ] && [ "$PORT" -le 65535 ] && port=$PORT || port=8080

# Show why Corteza isn't starting, and keep the deploy up.
notice() {
  if [ "$*" != "$(cat $NOTICE 2>/dev/null)" ]; then log "not started. $*"; printf '%s' "$*" > $NOTICE.new; mv $NOTICE.new $NOTICE; fi
  [ -n "$notice_pid" ] && return
  perl /opt/railway/notice.pl "$port" $NOTICE & notice_pid=$!
}
close_notice() {
  [ -n "$notice_pid" ] || return 0
  kill "$notice_pid" 2>/dev/null; wait "$notice_pid" 2>/dev/null; notice_pid=""
}
# A wrong variable can only be fixed by a new deploy, so wait for it.
halt() { notice "$*"; while :; do sleep 3600 & wait $!; done; }

[ -n "${PORT:-}" ] && [ "$port" != "$PORT" ] && halt "PORT must be 8080, the port the public domain points to."
if [ -n "${RAILWAY_ENVIRONMENT_ID:-}" ] && [ "${RAILWAY_VOLUME_MOUNT_PATH:-}" != /data ]; then
  halt "Attach a volume to this service at /data. Corteza keeps uploaded files there, and without it they would be lost at the next redeploy."
fi
DOMAIN=${DOMAIN:-${RAILWAY_PUBLIC_DOMAIN:-}}
[[ "$DOMAIN" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+(:[0-9]+)?$ ]] ||
  halt "DOMAIN must be the public address of this site without https:// or a path, like apps.example.com. The template sets it to the Railway domain, so check that the service has a public domain."
for name in AUTH_JWT_SECRET AUTH_CSRF_SECRET AUTH_EXTERNAL_COOKIE_SECRET; do
  value=${!name:-}
  [ ${#value} -ge 16 ] || halt "$name is missing or shorter than 16 characters. The template generates one. If this Corteza has been used before, put back the value it had."
done
[[ "${DB_DSN:-}" =~ ^postgres(ql)?://[^/]+@[^/]+/.+ ]] ||
  halt "DB_DSN must be the address of the Postgres service. The template sets it; put the reference back."

export DOMAIN DOMAIN_WEBAPP=${DOMAIN_WEBAPP:-$DOMAIN}
export HTTP_ADDR=":$port" STORAGE_PATH=/data
export HTTP_SSL_TERMINATED=${HTTP_SSL_TERMINATED:-true}
export CORREDOR_ENABLED=${CORREDOR_ENABLED:-false}
export LOG_LEVEL=${LOG_LEVEL:-warn}
cd /corteza || exit 1

sql() { PGCONNECT_TIMEOUT=5 psql "$DB_DSN" -v ON_ERROR_STOP=1 -qAtc "$1" 2>/tmp/railway-sql.txt; }
started=$SECONDS
until sql "select 1" >/dev/null; do
  if grep -qiE 'password authentication|role .* does not exist|database .* does not exist' /tmp/railway-sql.txt; then
    notice "Postgres refused the user name, password or database in DB_DSN. Postgres keeps the password it was created with, so if you changed a variable on that service, put the old value back."
  elif [ $((SECONDS - started)) -gt 60 ]; then
    notice "Waiting for Postgres to answer. Corteza starts by itself once it does. If this takes more than a few minutes, check the Postgres service."
  fi
  sleep 3 & wait $!
done

corteza() { corteza-server "$@" >/tmp/railway-setup.txt 2>&1 & child=$!; wait "$child"; local code=$?; child=""; return $code; }

# Anyone who can sign in, by password or through an outside service, counts. An account without
# either is the owner's from a first start that was cut short; it is made again.
ready=0
if [ "$(sql "select to_regclass('public.credentials') is not null and to_regclass('public.users') is not null")" = t ]; then
  ready=$(sql "select count(*) from credentials c join users u on u.id = c.rel_owner where u.kind <> 'sys'") || ready=unknown
fi
if [ "$ready" = 0 ]; then
  email=$(printf '%s' "${ADMIN_EMAIL:-}" | tr -d '[:space:]')
  password=${ADMIN_PASSWORD:-}
  [[ "$email" =~ ^[^@\']+@[^@\']+\.[^@\']+$ ]] || halt "ADMIN_EMAIL must be an email address. It is the name you sign in with."
  if [ ${#password} -lt 8 ] || [ ${#password} -gt 64 ] || ! [[ "$password" =~ [A-Z] && "$password" =~ [a-z] && "$password" =~ [0-9] ]]; then
    halt "ADMIN_PASSWORD must have 8 to 64 characters, with an upper case letter, a lower case letter and a digit. The template generates one."
  fi
  log "first start: preparing the database"
  for attempt in 1 2 3; do
    corteza settings set auth.internal.signup.enabled false &&
      [ "$(sql "select value from settings where name = 'auth.internal.signup.enabled' and rel_owner = 0")" = false ] && break
    tail -n 5 /tmp/railway-setup.txt
    [ $attempt = 3 ] && halt "The first start couldn't prepare the database. The reason is in this service's deploy logs."
    sleep 5 & wait $!
  done
  sql "begin; delete from role_members where rel_resource in (select 'corteza::system:user/' || id from users where lower(email) = lower('$email') and kind <> 'sys'); delete from users where lower(email) = lower('$email') and kind <> 'sys'; commit" || true
  corteza users add "$email" --role super-admin --password "$password"
  if [ "$(sql "select count(*) from credentials c join users u on u.id = c.rel_owner where lower(u.email) = lower('$email') and c.kind = 'password'")" != 1 ]; then
    grep -v '"level":"warn"' /tmp/railway-setup.txt | tail -n 5
    halt "The owner's account couldn't be created. Corteza stays closed until it exists, because its first visitor could otherwise claim it. The reason is in this service's deploy logs."
  fi
  log "created the owner's account $email"
elif [ "$ready" = unknown ]; then
  halt "The accounts in the database couldn't be read. Corteza stays closed until they can. Check the Postgres service, then redeploy."
fi
unset ADMIN_PASSWORD

close_notice
log "starting Corteza on port $port"
corteza-server serve-api & child=$!
wait "$child"; code=$?
# A second wait collects the real exit code when a signal interrupted the first one.
exit $code
