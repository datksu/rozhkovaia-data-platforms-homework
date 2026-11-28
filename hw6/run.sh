#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
ROOT="$PWD"
SOURCE=/srv/gpfdist/taxi_small.csv
CSV=/srv/gpfdist/team17/team17_kprozhkovaia_taxi.csv
PSQL=(psql -X -U team17 -d idp -v ON_ERROR_STOP=1 -P pager=off)
# Optional: PGHOST=team-05-nn bash run.sh
[[ $(id -un) == team17 ]] || { echo 'Run on team-05-en as team17' >&2; exit 1; }
mkdir -p "$ROOT/results"
LOG="$ROOT/results/run.log"
exec > >(tee "$LOG") 2>&1
owned=0
cleanup() {
  if [[ $owned == 1 ]]; then rm -f -- "$CSV"; fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
printf '=== Connection and preflight ===\n'
"${PSQL[@]}" -c 'SELECT current_user, current_database(), current_schema(), version();'
identity=$("${PSQL[@]}" -Atc "SELECT current_user = 'team17' AND current_database() = 'idp';")
[[ "$identity" == t ]] || { echo 'Unexpected database identity' >&2; exit 1; }
"${PSQL[@]}" -c 'SELECT content, role, status, hostname FROM gp_segment_configuration ORDER BY content, role;'
existing=$("${PSQL[@]}" -Atc "SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='team17' AND c.relname IN ('team17_kprozhkovaia_ext','team17_kprozhkovaia_taxi','team17_kprozhkovaia_daily');")
[[ "$existing" == 0 ]] || { echo 'Own target relations already exist; refusing to overwrite. See README.' >&2; exit 1; }
# Reserve only our own filename; never overwrite another file.
if ! (set -o noclobber; : > "$CSV"); then
  echo "Temporary CSV already exists: $CSV" >&2; exit 1
fi
owned=1
cp -- "$SOURCE" "$CSV"
chmod 644 "$CSV"
printf '\n=== CSV checks ===\n'
python3 "$ROOT/check_csv.py" "$CSV"
printf '\n=== SQL pipeline (one transaction) ===\n'
"${PSQL[@]}" --single-transaction \
  -f sql/01_external.sql -f sql/02_load.sql -f sql/03_distribution.sql \
  -f sql/04_analytics.sql -f sql/05_daily.sql -f sql/06_validate_cleanup.sql
rm -- "$CSV"
owned=0
[[ ! -e "$CSV" ]]
printf '\nCSV removed: %s\n' "$CSV"
"${PSQL[@]}" -c "SELECT to_regclass('team17.team17_kprozhkovaia_ext') IS NULL AS external_table_removed;"
removed=$("${PSQL[@]}" -Atc "SELECT to_regclass('team17.team17_kprozhkovaia_ext') IS NULL;")
[[ "$removed" == t ]] || { echo 'External table still exists' >&2; exit 1; }
echo 'HW6_SUCCESS' 
