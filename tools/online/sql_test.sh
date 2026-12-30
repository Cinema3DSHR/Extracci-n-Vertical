#!/usr/bin/env bash
# Aplica pg_stub.sql + todas las migraciones DOS veces (comprueba que se pueden repetir) y corre sql_test.sql.
# En una PC:  pg_ctlcluster 16 main start && runuser -u postgres -- env PGUSER=postgres bash tools/online/sql_test.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
DB=ev_test
psql -v ON_ERROR_STOP=1 -q -d postgres -c "drop database if exists $DB" -c "create database $DB"
psql -v ON_ERROR_STOP=1 -q -d $DB -f tools/online/pg_stub.sql
for pass in 1 2; do
	for f in supabase/migrations/*.sql; do
		echo "pasada $pass: $f"
		psql -v ON_ERROR_STOP=1 -q -d $DB -f "$f"
	done
done
for pass in 1 2; do python3 tools/online/servidor.py sql | psql -v ON_ERROR_STOP=1 -q -d $DB; done                # catálogo, reglas, eventos y rivales
psql -v ON_ERROR_STOP=1 -d $DB -f tools/online/sql_test.sql 2>&1 | tee /tmp/sql_test.out
psql -v ON_ERROR_STOP=1 -q -d $DB -f tools/online/mundo_test.sql 2>&1 | tee -a /tmp/sql_test.out
if [ -n "${LIBRO:-}" ]; then psql -q -d $DB -v archivo="$LIBRO" -f tools/online/libro_test.sql 2>&1 | tee -a /tmp/sql_test.out; grep -q "LIBRO OK" /tmp/sql_test.out; fi      # lo que jugó tests/libro.tscn
grep -q "SQL_TEST OK" /tmp/sql_test.out && grep -q "MUNDO_TEST OK" /tmp/sql_test.out
