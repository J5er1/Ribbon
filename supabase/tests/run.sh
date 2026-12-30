#!/usr/bin/env bash
# Every migration, in order, on a throwaway Postgres, and then the tests.
# Needs only a local Postgres (15 or newer); touches no Supabase project.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bin="${PGBIN:-$(pg_config --bindir 2>/dev/null || ls -d /usr/lib/postgresql/*/bin | tail -1)}"
dir="$(mktemp -d)"
as=(env)
# Postgres will not run as root.
if [ "$(id -u)" = 0 ]; then chown postgres "$dir"; as=(runuser -u postgres --); fi
trap '"${as[@]}" "$bin/pg_ctl" -D "$dir/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$dir"' EXIT
cd "$dir"
"${as[@]}" "$bin/initdb" -D "$dir/data" -U postgres -A trust >/dev/null
"${as[@]}" "$bin/pg_ctl" -D "$dir/data" -o "-k $dir -c listen_addresses=''" -l "$dir/log" -w start >/dev/null
sql() { "$bin/psql" -h "$dir" -U postgres -v ON_ERROR_STOP=1 -q "$@"; }
sql < "$here/supabase_stand_in.sql"
for file in "$here"/../migrations/*.sql; do
  # On the live project and in no migration: made by hand, some time before
  # this one altered it.
  case "$file" in *20261019120000*)
    sql -c "create policy cards_insert on public.cards for insert with check (public.is_member(public.reading_room(reading_id)))" ;;
  esac
  # pg_net is Supabase's own; the stand-in has the one function used of it.
  sed '/^create extension .*pg_net/d' "$file" | sql -1 2>"$dir/err" || { echo "failed: $(basename "$file")"; cat "$dir/err"; exit 1; }
done
# The newest, twice: a second run must change nothing and refuse nothing.
newest="$(ls "$here"/../migrations/*.sql | tail -1)"
sql -1 < "$newest" 2>/dev/null || { echo "not safe to run twice: $(basename "$newest")"; exit 1; }
for test in "$here"/*.sql; do
  [ "$(basename "$test")" = supabase_stand_in.sql ] && continue
  sql -o /dev/null < "$test"
done
