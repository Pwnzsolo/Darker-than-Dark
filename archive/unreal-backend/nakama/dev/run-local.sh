#!/usr/bin/env bash
# Builds Nakama and the Lewter module from source with matching toolchains, then runs Nakama
# against PostgreSQL. Works on Linux, macOS and WSL. Needs Go (any recent version; the right
# toolchain is downloaded automatically), a C compiler, psql, and a running PostgreSQL 14+.
#
#   PG=postgres:postgres@localhost:5432 backend/nakama/dev/run-local.sh
set -euo pipefail
NAKAMA_VERSION=v3.43.1   # must match nakama-common and pinned deps in backend/nakama/go.mod
GO_TOOLCHAIN=go1.27.5    # the Go version Nakama $NAKAMA_VERSION declares
PG=${PG:-postgres:postgres@localhost:5432}

here=$(cd "$(dirname "$0")" && pwd)
out="$here/../.nakama"
mkdir -p "$out/modules" "$out/data" "$out/bin"

echo "building nakama $NAKAMA_VERSION"
GOTOOLCHAIN=$GO_TOOLCHAIN GOBIN="$out/bin" GOFLAGS=-trimpath CGO_ENABLED=1 \
  go install "github.com/heroiclabs/nakama/v3@$NAKAMA_VERSION"
echo "building lewter module"
(cd "$here/.." && GOTOOLCHAIN=$GO_TOOLCHAIN CGO_ENABLED=1 go build -buildmode=plugin -trimpath -o "$out/modules/lewter.so" .)

psql "postgres://$PG/postgres" -tAc "SELECT 1 FROM pg_database WHERE datname='nakama'" | grep -q 1 \
  || psql "postgres://$PG/postgres" -c "CREATE DATABASE nakama"
psql "postgres://$PG/nakama" -qc "CREATE SCHEMA IF NOT EXISTS ledger"
sed -e "s#@@PG@@#$PG#g" -e "s#@@OUT@@#$out#g" "$here/config.yml" > "$out/config.yml"

"$out/bin/nakama" migrate up --database.address "$PG/nakama?sslmode=disable"
exec "$out/bin/nakama" --config "$out/config.yml"
