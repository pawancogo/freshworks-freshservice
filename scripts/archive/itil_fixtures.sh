#!/bin/bash

APP_FIXTURES_PATH="db/itil/fixtures"
# Copying Fixtures to handle Jobs enqueued by older version during deployment.
# Can remove from `db/itil/fixtures` in subsequent deployment.

# change
CHANGE_FIXTURES_PATH="components/change/db/fixtures"
mkdir -p "${CHANGE_FIXTURES_PATH}"

declare -a change_fixtures=("960_change_management")
for fixture in "${change_fixtures[@]}"; do
  cp -v "${APP_FIXTURES_PATH}/${fixture}.rb" "${CHANGE_FIXTURES_PATH}"
done

# itil
ITIL_FIXTURES_PATH="components/itil/db/fixtures"
mkdir -p "${ITIL_FIXTURES_PATH}"

declare -a itil_fixtures=("845_itil_modules")
for fixture in "${itil_fixtures[@]}"; do
  cp -v "${APP_FIXTURES_PATH}/${fixture}.rb" "${ITIL_FIXTURES_PATH}"
done
