#!/bin/bash
set -euo pipefail
mkdir -p artifacts
suite=${NAMI_SUITE:-all}
case "$suite" in
  all|frontend|backend|browser|smoke) ;;
  *) echo "Unknown CI suite: $suite" >&2; exit 2 ;;
esac

run_suite() {
  if [[ $suite == all || $suite == smoke ]]; then
    curl -fsS --retry 15 --retry-connrefused --retry-delay 1 http://production:8080/health | grep -F '"status":"ready"'
    curl -fsS http://production:8080/ | grep -F 'id="root"'
  fi
  if [[ $suite == all || $suite == frontend ]]; then
    npm --prefix frontend run lint
  fi
  if [[ $suite != smoke && $suite != backend ]]; then
    npm --prefix frontend run build -- --outDir ../src/Nami.Api/wwwroot --emptyOutDir
  fi
  if [[ $suite != smoke && $suite != frontend ]]; then
    dotnet build src/Nami.Api --no-restore
  fi
  if [[ $suite == all || $suite == backend ]]; then
    dotnet build tests/PlanPersistence --no-restore
    dotnet build tests/EditorSessionHost --no-restore
    python3 -B -m unittest discover -s tests -p '*.py' -v
  fi
  if [[ $suite == all || $suite == browser ]]; then
    PYTHONPATH=tests python3 -B docker/browser.py
  fi
}
run_suite 2>&1 | tee artifacts/ci.log
