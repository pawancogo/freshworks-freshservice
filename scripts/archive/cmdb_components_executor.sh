#!/bin/bash

# Move to repository root
cd ..

# Checkout new branch
git checkout -b "cmdb_comp_build_$(date '+%Y%m%d_%H%M%S')"
#git checkout -b "cmdb_comp_build_qa_5"

printf '%.0s#' {1..100}
printf "\nProcessing Asset Component\n"
sh scripts/asset_component.sh
printf "\nCompleted Asset Component\n"

printf '%.0s#' {1..100}
printf "\nProcessing Contract Component\n"
sh scripts/contract_component.sh
printf "\nCompleted Contract Component\n"

printf '%.0s#' {1..100}
printf "\nProcessing Software Component\n"
sh scripts/software_component.sh
printf "\nCompleted Software Component\n"

printf '%.0s#' {1..100}
printf "\nProcessing CMDB Component\n"
sh scripts/cmdb_component.sh
printf "\nCompleted CMDB Component\n"

#---------------------------------Git add----------------------------------------------------------------
git add components
