#!/bin/sh
set -eu
cd "$(dirname "$0")"
exec sh ../../../assurance/formal/check.sh
