#!/bin/bash

APP_FIXTURES_PATH="db/itil/fixtures"
# ams, dashboard - no fixtures

# pom
POM_FIXTURES_PATH="components/pom/db/fixtures"
mkdir -p "${POM_FIXTURES_PATH}"

declare -a pom_fixtures=("812_purchase_order_forms" "813_purchase_order_email_notification" "814_purchase_order")
for fixture in "${pom_fixtures[@]}"; do
  cp -v "${APP_FIXTURES_PATH}/${fixture}.rb" "${POM_FIXTURES_PATH}"
done

# solution
SOLUTION_FIXTURES_PATH="components/solution/db/fixtures"
mkdir -p "${SOLUTION_FIXTURES_PATH}"

declare -a solution_fixtures=("021_solutions")
for fixture in "${solution_fixtures[@]}"; do
  cp -v "${APP_FIXTURES_PATH}/${fixture}.rb" "${SOLUTION_FIXTURES_PATH}"
done
