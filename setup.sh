#!/bin/bash
# Installs the tools on a new Ubuntu 24.04 cloud machine. Safe to run again.
# Do not run it on a machine where you do not want packages installed.
set -e
cd "$(dirname "$0")"
PROJECT=$PWD
SUDO=""; [ "$(id -u)" = 0 ] || SUDO=sudo

echo "== Packages"
$SUDO apt-get update -q
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -q gnucobol3 postgresql libpq-dev unixodbc-dev \
  libspdlog-dev autoconf automake libtool bison flex pkg-config build-essential git python3-pytest

echo "== GixSQL (makes EXEC SQL work)"
if [ ! -x /opt/gixsql/bin/gixpp ]; then
  WORK=$(mktemp -d); cd "$WORK"
  git clone -q https://github.com/mridoni/gixsql; cd gixsql
  git checkout -q 69e26719ecaca2c31bdf91d7add270b1c0ce2286
  # fixes a bug with COMP numbers on PostgreSQL
  sed -i 's/CBL_FIELD_IS_BINARY(paramFlags\[i\]) ? 1 : 0/0/' runtime/libgixsql-pgsql/DbInterfacePGSQL.cpp
  touch extra_files.mk
  autoreconf -if > build.log 2>&1 || { tail -40 build.log; exit 1; }
  ./configure CXXFLAGS="-O2 -include cstdint" --disable-mysql --disable-oracle --prefix=/opt/gixsql >> build.log 2>&1 || { tail -40 build.log; exit 1; }
  make -j2 >> build.log 2>&1 || { tail -40 build.log; exit 1; }
  $SUDO make install >> build.log 2>&1 || { tail -40 build.log; exit 1; }
  cd "$PROJECT"; rm -rf "$WORK"
fi

echo "== Database"
$SUDO service postgresql start
for i in $(seq 20); do pg_isready -q -h localhost && break; sleep 1; done
if [ ! -f .env ]; then
  PW=$(openssl rand -hex 16)
  (umask 077; printf 'export EB_DSN="pgsql://localhost:5432/ebill?autocommit=off"\nexport EB_AUTH="ebill.%s"\n' "$PW" > .env)
fi
source .env
pg() { $SUDO runuser -u postgres -- psql -qtA -v ON_ERROR_STOP=1 "$@"; }
cd /
[ "$(pg -c "SELECT 1 FROM pg_roles WHERE rolname='ebill'")" = 1 ] || pg -c "CREATE ROLE ebill LOGIN"
pg -c "ALTER ROLE ebill PASSWORD '${EB_AUTH#*.}'"
[ "$(pg -c "SELECT 1 FROM pg_database WHERE datname='ebill'")" = 1 ] || pg -c "CREATE DATABASE ebill OWNER ebill"
cd "$PROJECT"
echo "Setup finished. Next: bash build.sh"
