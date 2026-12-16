#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
dbt debug --profiles-dir .
dbt build --profiles-dir .
