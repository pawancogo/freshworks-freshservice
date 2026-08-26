#!/bin/bash

# Move to repository root
cd ..

# Checkout new branch
git checkout -b "pcr_comp_build_$(date '+%Y%m%d_%H%M%S')"

printf '%.0s#' {1..100}
printf "\nProcessing Problem Component\n"
sh scripts/problem_component.sh
printf "\nCompleted Problem Component\n"

printf '%.0s#' {1..100}
printf "\nProcessing Change Component\n"
sh scripts/change_component.sh
printf "\nCompleted Change Component\n"

printf '%.0s#' {1..100}
printf "\nProcessing Release Component\n"
sh scripts/release_component.sh
printf "\nCompleted Release Component\n"

printf '%.0s#' {1..100}
printf "\nProcessing Itil Component\n"
sh scripts/itil_component.sh
printf "\nCompleted Itil Component\n"

printf '%.0s#' {1..100}
printf "\nProcessing rubocop autocorrect\n"
#sh scripts/pcr_rubocop.sh
printf "\nCompleted rubocop autocorrect\n"

printf '%.0s#' {1..100}
printf "\nProcessing migration files\n"
sh scripts/pcr_migrations.sh
printf "\nCompleted migration files\n"

printf '%.0s#' {1..100}
printf "\nProcessing PCR fixtures\n"
sh scripts/itil_fixtures.sh
printf "\nCompleted PCR fixtures\n"

printf '%.0s#' {1..100}
printf "\nProcessing other fixtures\n"
sh scripts/other_fixtures.sh
printf "\nCompleted other fixtures\n"

#---------------------------------Git add----------------------------------------------------------------
git add components
