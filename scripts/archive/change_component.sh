#!/bin/bash

#---------------------------------Start------------------------------------------------------------------
COMPONENT_NAME="change"
readonly COMPONENT_NAME

NAMESPACE="itil"
readonly NAMESPACE

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create helpdesk component
rails g custom_engine $COMPONENT_NAME --namespace $NAMESPACE

#---------------------------------Gemspec------------------------------------------------------------------
# Entering in component directory
cd ${COMPONENT_PATH} || exit
# Update gemspec
sed -i '' 's/4.2.11.1/4.2.11.3/; s/AuthorName/Surabhi Ojha/; s/firstname.lastname/surabhi.ojha/' "${COMPONENT_NAME}.gemspec"
sed -i '' 's~https://github.com/freshdesk/itildesk/components/change~https://github.com/freshdesk/itildesk/tree/prestaging/components/change~g' "${COMPONENT_NAME}.gemspec"
# Delete isolate_namespace
sed -i '' '/isolate_namespace/d' "lib/${COMPONENT_NAME}/engine.rb"

# Exiting from component directory to repo root
cd ../..

#---------------------------------Models------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Model Files"
APP_MODELS_PATH="app/models/itil"
readonly APP_MODELS_PATH
COMPONENT_MODELS_PATH="${COMPONENT_PATH}/app/models/itil"
readonly COMPONENT_MODELS_PATH
mkdir -p "${COMPONENT_MODELS_PATH}"

# Declare model files to be moved from $APP_MODELS_PATH
declare -a change_models=("change" "backout_plan" "change_impact" "change_plan" "change_reason"
  "change_review" "change_state" "change_cust_field" "change_analysis_plan" "change_ms_value" "change_window" "change_event" "cab_agenda")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${change_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done

#---change---
COMPONENT_MODELS_CHANGE_PATH="${COMPONENT_PATH}/app/models/itil/change"
readonly COMPONENT_MODELS_CHANGE_PATH
mkdir -p "${COMPONENT_MODELS_CHANGE_PATH}"
mv -v "app/models/itil/change/acts_as_api.rb" "${COMPONENT_MODELS_CHANGE_PATH}"

#---filters---
COMPONENT_MODELS_FILTERS_PATH="${COMPONENT_PATH}/app/models/itil/filters"
readonly COMPONENT_MODELS_FILTERS_PATH
mkdir -p "${COMPONENT_MODELS_FILTERS_PATH}"
mv -v "app/models/itil/filters/custom_change_filter.rb" "${COMPONENT_MODELS_FILTERS_PATH}"

#--concerns---
COMPONENT_MODELS_CONCERNS_PATH="${COMPONENT_PATH}/app/models/concerns/itil"
readonly COMPONENT_MODELS_CONCERNS_PATH
mkdir -p "${COMPONENT_MODELS_CONCERNS_PATH}"
mv -v "app/models/concerns/itil/change_planning.rb" "${COMPONENT_MODELS_CONCERNS_PATH}"
sed -i '' 's/module Concerns::Itil::ChangePlanning/module Itil::ChangePlanning/;' "${COMPONENT_MODELS_CONCERNS_PATH}/change_planning.rb"

declare -a change_concern_models=("backout_plan" "change_impact" "change_plan" "change_reason" "change_review" "change_analysis_plan")
for model in "${change_concern_models[@]}"; do
  sed -i '' 's/include Concerns::Itil::ChangePlanning/include Itil::ChangePlanning/;' "${COMPONENT_MODELS_PATH}/${model}.rb"
done

#---------------------------------Controllers------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"
## Controllers
APP_CONTROLLERS_PATH="app/controllers/itil/"
readonly APP_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/itil"
readonly COMPONENT_CONTROLLERS_PATH

mkdir -p "${COMPONENT_CONTROLLERS_PATH}"

# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
declare -a change_controllers=("changes")

# Move files from $APP_CONTROLLERS_PATH to $COMPONENT_CONTROLLERS_PATH
for controller in "${change_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
done

#---------------------------------Views------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"
# Move change erb files
# Note: This could be done before replacing named path, but partials are rendered from main app controllers.
mkdir -p "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/changes" "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/change_window" "${COMPONENT_PATH}/app/views/itil"

#---------------------------------Config------------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/files/change/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------API-Controllers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API controllers"
COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/change"
readonly COMPONENT_API_CONTROLLERS_PATH

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}"
declare -a api_controllers=("api_changes" "change_windows" "cab_meetings" "api_change_tasks" "api_change_notes")

for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/itil/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
  sed -i '' 's/ApiApplicationController/Change::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
done

sed -i '' 's/Itil::ApiChangesController/Change::ChangesController/;' "${COMPONENT_API_CONTROLLERS_PATH}/api_changes_controller.rb"
mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_changes_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/changes_controller.rb"

sed -i '' 's/Itil::ApiChangeNotesController/Change::ChangeNotesController/;' "${COMPONENT_API_CONTROLLERS_PATH}/api_change_notes_controller.rb"
sed -i '' 's/:api_change_note/:change_note/;' "${COMPONENT_API_CONTROLLERS_PATH}/api_change_notes_controller.rb"
mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_change_notes_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/change_notes_controller.rb"

sed -i '' 's/Itil::ApiChangeTasksController/Change::ChangeTasksController/;' "${COMPONENT_API_CONTROLLERS_PATH}/api_change_tasks_controller.rb"
sed -i '' 's/:api_change_task/:change_task/;' "${COMPONENT_API_CONTROLLERS_PATH}/api_change_tasks_controller.rb"
mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_change_tasks_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/change_tasks_controller.rb"

sed -i '' 's/Itil::ChangeWindowsController/Change::ChangeWindowsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/change_windows_controller.rb"
sed -i '' 's/Itil::CabMeetingsController/Change::CabMeetingsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/cab_meetings_controller.rb"
# inherited changes
sed -i '' 's/Itil::ChangeWindowsController/Change::ChangeWindowsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/cab_meetings_controller.rb"

# ChangeFiltersController move
mv -v "api/app/controllers/change_filters_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
sed -i '' 's/ChangeFiltersController/Change::ChangeFiltersController/;' "${COMPONENT_API_CONTROLLERS_PATH}/change_filters_controller.rb"

mv -v "api/app/controllers/change_personalised_columns_views_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/personalised_columns_views_controller.rb"

#----------------------application_controller--------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} application_controller"
#Move itil/change/application_controller to itil/application_controller
mv -v "${COMPONENT_CONTROLLERS_PATH}/change/application_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}"
#Set namespace as 'Change' for 'ApplicationController'
sed -i '' 's/module Itil::Change/module Change/;' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

#---------------------------------Blueprints------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"

COMPONENT_BLUEPRINT_ITIL_PATH="${COMPONENT_PATH}/app/blueprints/itil"
readonly COMPONENT_BLUEPRINT_ITIL_PATH
mkdir -p "${COMPONENT_BLUEPRINT_ITIL_PATH}"
# TODO: Move to `Change` namespace
mv -v "app/blueprints/itil/change_blueprint.rb" "${COMPONENT_BLUEPRINT_ITIL_PATH}"
# This Itil::ChangeBlueprint blueprinter is used as Itil.const_get("#{@parent_class}Blueprint") hence not moving it under change
#--Itil::ChangeBlueprint - Change::ChangeBlueprint
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "${COMPONENT_API_CONTROLLERS_PATH}/cab_meetings_controller.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "app/blueprints/helpdesk/ticket_blueprint.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "app/controllers/support/search_v2/support_results_render.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "components/change/app/blueprints/change/cab_agenda_blueprint.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "components/change/app/blueprints/change/change_window_blueprint.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "${COMPONENT_API_CONTROLLERS_PATH}/changes_controller.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "components/change/app/controllers/itil/changes_controller.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "app/blueprints/itil/problem_blueprint.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "${COMPONENT_MODELS_PATH}/change.rb"
#sed -i '' 's/Itil::ChangeBlueprint/Change::ChangeBlueprint/;' "${COMPONENT_API_CONTROLLERS_PATH}/change_windows_controller.rb"

COMPONENT_BLUEPRINT_PATH="${COMPONENT_PATH}/app/blueprints/change"
readonly COMPONENT_BLUEPRINT_PATH
mkdir -p "${COMPONENT_BLUEPRINT_PATH}"

declare -a blueprints=("change_window" "change_event" "cab_agenda" "api_change_stats" "change_filter")
for blueprint in "${blueprints[@]}"; do
  mv -v "app/blueprints/itil/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
  sed -i '' 's/class Itil::/class Change::/;' "${COMPONENT_BLUEPRINT_PATH}/${blueprint}_blueprint.rb"
done

#---------------------------------Lib-constants------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"

mkdir -p "${COMPONENT_PATH}/lib/itil/change"

# TODO: Move to `Change` namespace
mv -v "lib/itil/change_constants.rb" "${COMPONENT_PATH}/lib/itil"
mv -v "lib/itil/change/filter.rb" "${COMPONENT_PATH}/lib/itil/change"

COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib/change"
readonly COMPONENT_LIB_PATH

mv -v "lib/itil/matching_windows_helper.rb" "${COMPONENT_LIB_PATH}"
mv -v "lib/itil/change_window_helper.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/Itil::ChangeWindowHelper/::Change::ChangeWindowHelper/;' "app/workers/itil/recurrence_window.rb"

mkdir -p "${COMPONENT_PATH}/app/constants/change"
mv -v "api/app/constants/itil/api_change_window_constants.rb" "${COMPONENT_PATH}/app/constants/change"
# ChangeFilterQueryHash
mv -v "api/lib/change_filter_query_hash.rb" "${COMPONENT_LIB_PATH}"
# Itil::ChangeEventHelper
mv -v "lib/itil/change_event_helper.rb" "${COMPONENT_LIB_PATH}"

#---------------------------------Helpers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} helper files"
COMPONENT_HELPER_PATH="${COMPONENT_PATH}/app/helpers/change"
readonly COMPONENT_HELPER_PATH
mkdir -p "${COMPONENT_HELPER_PATH}"
mv -v "app/helpers/itil/changes_helper.rb" "${COMPONENT_HELPER_PATH}"

sed -i '' '/helper Admin::BusinessRulesHelper/ i\
  \  helper Change::ChangesHelper
  ' "${COMPONENT_CONTROLLERS_PATH}/changes_controller.rb"

#---------------------------------Validations------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} validation files"
mkdir -p "${COMPONENT_PATH}/app/validations/itil"
# TODO: Move to `Change` namespace
mv -v "api/app/validations/itil/api_change_validation.rb" "${COMPONENT_PATH}/app/validations/itil"

#---------------------------------Drops------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} drop files"
COMPONENT_DROP_PATH="${COMPONENT_PATH}/app/drops/change"
readonly COMPONENT_DROP_PATH
mkdir -p "${COMPONENT_DROP_PATH}"

declare -a drops=("change" "cab_agenda" "change_window")
for drop in "${drops[@]}"; do
  mv -v "app/drops/itil/${drop}_drop.rb" "${COMPONENT_DROP_PATH}"
  sed -i '' 's/class Itil::/class Change::/;' "${COMPONENT_DROP_PATH}/${drop}_drop.rb"
done

#--Itil::ChangeDrop - Change::ChangeDrop
sed -i '' 's/Itil::ChangeDrop/Change::ChangeDrop/;' "${COMPONENT_MODELS_PATH}/change.rb"

#--Itil::CabAgendaDrop - Change::CabAgendaDrop
sed -i '' 's/Itil::CabAgendaDrop/Change::CabAgendaDrop/;' "${COMPONENT_MODELS_PATH}/cab_agenda.rb"

#--Itil::ChangeWindowDrop - Change::ChangeWindowDrop
sed -i '' 's/Itil::ChangeWindowDrop/Change::ChangeWindowDrop/;' "${COMPONENT_MODELS_PATH}/change_window.rb"

#---------------------------------Rspec------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"

#--controller--
COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/itil"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}"

mv -v "spec/controllers/itil/changes_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_PATH}/changes_controller_spec.rb"

#--models--
COMPONENT_SPEC_MODEL_PATH="${COMPONENT_PATH}/spec/models/itil"
readonly COMPONENT_SPEC_MODEL_PATH
mkdir -p "${COMPONENT_SPEC_MODEL_PATH}"

declare -a spec_models=("change" "backout_plan" "change_impact" "change_plan" "change_reason")
for model in "${spec_models[@]}"; do
  mv -v "spec/models/itil/${model}_spec.rb" "${COMPONENT_SPEC_MODEL_PATH}"
  sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_MODEL_PATH}/${model}_spec.rb"
done

#--factories--
COMPONENT_SPEC_FACTORY_PATH="${COMPONENT_PATH}/spec/factories/itil"
readonly COMPONENT_SPEC_FACTORY_PATH
mkdir -p "${COMPONENT_SPEC_FACTORY_PATH}"
mv -v "spec/factories/itil/change.rb" "${COMPONENT_SPEC_FACTORY_PATH}"
mv -v "spec/factories/itil/time_sheet.rb" "${COMPONENT_SPEC_FACTORY_PATH}"

#--adding the engine.rb with factories initializer.
cp "scripts/files/${COMPONENT_NAME}/engine.rb" "${COMPONENT_PATH}/lib/${COMPONENT_NAME}/engine.rb"

#---------------------------------Minitest------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"

#--test_helper.rb--
sed -i '' 's/module Itil::Change/module Change/;' "${COMPONENT_PATH}/test/test_helper.rb"

#--controller--
COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/change"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"

declare -a test_controllers=("api_changes" "change_windows" "cab_meetings" "api_change_tasks")
for file in "${test_controllers[@]}"; do
  mv -v "test/api/functional/itil/${file}_controller_test.rb" "${COMPONENT_TEST_PATH}/"
  sed -i '' 's/ActionController::TestCase/Change::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
done

mv -v "test/api/functional/itil/time_entries_controller_test.rb" "${COMPONENT_PATH}/test/controllers/itil/"
sed -i '' "s/ActionController::TestCase/Change::TestCase/; s;api/app/controllers/itil/time_entries_controller.rb;${COMPONENT_PATH}/test/controllers/itil/time_entries_controller_test.rb;g" "${COMPONENT_PATH}/test/controllers/itil/time_entries_controller_test.rb"

mv -v "${COMPONENT_TEST_PATH}/api_changes_controller_test.rb" "${COMPONENT_TEST_PATH}/changes_controller_test.rb"
sed -i '' 's/Itil::ApiChangesControllerTest/Change::ChangesControllerTest/;' "${COMPONENT_TEST_PATH}/changes_controller_test.rb"
sed -i '' "s;api/app/controllers/itil/api_changes_controller.rb;${COMPONENT_API_CONTROLLERS_PATH}/changes_controller.rb;g" "${COMPONENT_TEST_PATH}/changes_controller_test.rb"

sed -i '' 's/module Itil/module Change/;' "${COMPONENT_TEST_PATH}/change_windows_controller_test.rb"
sed -i '' 's/module Itil/module Change/;' "${COMPONENT_TEST_PATH}/cab_meetings_controller_test.rb"
sed -i '' 's/Itil::ChangeWindowsController/Change::ChangeWindowsController/;' "${COMPONENT_TEST_PATH}/cab_meetings_controller_test.rb"
sed -i '' 's/Itil::ApiChangeTasksControllerTest/Change::ChangeTasksControllerTest/;' "${COMPONENT_TEST_PATH}/api_change_tasks_controller_test.rb"
sed -i '' 's/api_change_task/change_task/;' "${COMPONENT_TEST_PATH}/api_change_tasks_controller_test.rb"
mv -v "${COMPONENT_TEST_PATH}/api_change_tasks_controller_test.rb" "${COMPONENT_TEST_PATH}/change_tasks_controller_test.rb"

# ChangeFiltersControllerTest
mv -v "test/api/functional/change_filters_controller_test.rb" "${COMPONENT_TEST_PATH}"
sed -i '' 's/ActionController::TestCase/Change::TestCase/;' "${COMPONENT_TEST_PATH}/change_filters_controller_test.rb"
sed -i '' 's/ChangeFiltersControllerTest/Change::ChangeFiltersControllerTest/;' "${COMPONENT_TEST_PATH}/change_filters_controller_test.rb"
sed -i '' "s~require_relative '../test_helper'~require_relative '../../test_helper'~;" "${COMPONENT_TEST_PATH}/change_filters_controller_test.rb"

#--helpers--
COMPONENT_TEST_HELPER_PATH="${COMPONENT_PATH}/test/helpers/change"
readonly COMPONENT_TEST_HELPER_PATH
mkdir -p "${COMPONENT_TEST_HELPER_PATH}"

declare -a test_helpers=("change_window" "changes" "change_task")
for file in "${test_helpers[@]}"; do
  mv -v "test/core/helpers/${file}_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
  sed -i '' 's/module /module Change::/;' "${COMPONENT_TEST_HELPER_PATH}/${file}_test_helper.rb"
done

#--ChangeWindowsTestHelper -- Change::ChangeWindowsTestHelper
#--change_windows_controller_test--
sed -i '' 's/include ChangeWindowsTestHelper/include Change::ChangeWindowsTestHelper/;' "${COMPONENT_TEST_PATH}/change_windows_controller_test.rb"
sed -i '' "3i\\
require_relative '../../helpers/change/change_window_test_helper'" "${COMPONENT_TEST_PATH}/change_windows_controller_test.rb"
sed -i '' '3G' "${COMPONENT_TEST_PATH}/change_windows_controller_test.rb"

#--cab_meetings_controller_test--
sed -i '' 's/include ChangeWindowsTestHelper/include Change::ChangeWindowsTestHelper/;' "${COMPONENT_TEST_PATH}/cab_meetings_controller_test.rb"
sed -i '' '2G' "${COMPONENT_TEST_PATH}/cab_meetings_controller_test.rb"
sed -i '' "3i\\
require_relative '../../helpers/change/change_window_test_helper'" "${COMPONENT_TEST_PATH}/cab_meetings_controller_test.rb"
sed -i '' '3G' "${COMPONENT_TEST_PATH}/cab_meetings_controller_test.rb"

#--ChangesTestHelper -- Change::ChangesTestHelper
sed -i '' 's/include ChangesTestHelper/include Change::ChangesTestHelper/;' "${COMPONENT_TEST_PATH}/changes_controller_test.rb"
sed -i '' "5i\\
require_relative '../../helpers/change/changes_test_helper'" "${COMPONENT_TEST_PATH}/changes_controller_test.rb"
sed -i '' '5G' "${COMPONENT_TEST_PATH}/changes_controller_test.rb"

#--ChangeTaskTestHelper -- Change::ChangeTaskTestHelper
sed -i '' 's/include ChangeTaskTestHelper/include Change::ChangeTaskTestHelper/;' "${COMPONENT_TEST_PATH}/change_tasks_controller_test.rb"
sed -i '' '2G' "${COMPONENT_TEST_PATH}/change_tasks_controller_test.rb"
sed -i '' "3i\\
require_relative '../../helpers/change/change_task_test_helper'" "${COMPONENT_TEST_PATH}/change_tasks_controller_test.rb"

#--ChangeFiltersTestHelper -- Change::ChangeFiltersTestHelper
mv -v "test/api/helpers/change_filters_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
sed -i '' 's/ChangeFiltersTestHelper/Change::ChangeFiltersTestHelper/;' "${COMPONENT_TEST_HELPER_PATH}/change_filters_test_helper.rb"
sed -i '' 's/include ChangeFiltersTestHelper/include Change::ChangeFiltersTestHelper/;' "${COMPONENT_TEST_PATH}/change_filters_controller_test.rb"
sed -i '' "4i\\
require_relative '../../helpers/change/change_filters_test_helper'" "${COMPONENT_TEST_PATH}/change_filters_controller_test.rb"
sed -i '' '4G' "${COMPONENT_TEST_PATH}/change_filters_controller_test.rb"

#---------------------------------Workers------------------------------------------------------------------
echo "Moving Worker file"
COMPONENT_WORKER_PATH="${COMPONENT_PATH}/app/workers/change"
readonly COMPONENT_WORKER_PATH
mkdir -p "${COMPONENT_WORKER_PATH}"

cp -v "app/workers/itil/recurrence_window.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/module Itil/module Change/;' "${COMPONENT_WORKER_PATH}/recurrence_window.rb"
sed -i '' 's/::Change::ChangeWindowHelper/Change::ChangeWindowHelper/;' "${COMPONENT_WORKER_PATH}/recurrence_window.rb"

#---------------------------------Miscellaneous------------------------------------------------------------------
echo "Miscellaneous"
# Require this for - BusinessRules::Executor.const_get(:Change) - to load properly
sed -i '' "/frozen_string_literal/ a\\
  \require_relative 'executor/change.rb'
  " "lib/business_rules/exec_controller_methods.rb"

#----------------------Replace Lib, Helper, Validation etc. names----------------------------------------
declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components")
for directory in "${directories[@]}"; do
  echo "Replacing ${COMPONENT_NAME} lib names in ${directory}"
  # Controller
  grep --include=\*.rb -rlw "ChangePersonalisedColumnsViewsController" "$directory" | xargs sed -i '' "s;[[:<:]]ChangePersonalisedColumnsViewsController[[:>:]];Change::PersonalisedColumnsViewsController;g"

  # Lib
  grep --include=\*.rb -rlw "Itil::MatchingWindowsHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::MatchingWindowsHelper[[:>:]];Change::MatchingWindowsHelper;g"
  grep --include=\*.rb -rlw "Itil::ChangeWindowHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ChangeWindowHelper[[:>:]];Change::ChangeWindowHelper;g"
  grep --include=\*.rb -rlw "Itil::ApiChangeWindowConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiChangeWindowConstants[[:>:]];Change::ApiChangeWindowConstants;g"
  grep --include=\*.rb -rlw "ChangeFilterQueryHash" "$directory" | xargs sed -i '' "s;[[:<:]]ChangeFilterQueryHash[[:>:]];Change::ChangeFilterQueryHash;g"
  grep --include=\*.rb -rlw "Itil::ChangeEventHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ChangeEventHelper[[:>:]];Change::ChangeEventHelper;g"

  # Helpers
  grep --include=\*.{rb,erb} -rlw "Itil::ChangesHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ChangesHelper[[:>:]];Change::ChangesHelper;g"

  # Workers
  grep --include=\*.rb -rlw "Itil::RecurrenceWindow" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::RecurrenceWindow[[:>:]];Change::RecurrenceWindow;g"

  # Blueprints
  grep --include=\*.rb -rlw "Itil::ChangeWindowBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ChangeWindowBlueprint[[:>:]];Change::ChangeWindowBlueprint;g"
  grep --include=\*.rb -rlw "Itil::ChangeEventBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ChangeEventBlueprint[[:>:]];Change::ChangeEventBlueprint;g"
  grep --include=\*.rb -rlw "Itil::CabAgendaBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::CabAgendaBlueprint[[:>:]];Change::CabAgendaBlueprint;g"
  grep --include=\*.rb -rlw "Itil::ApiChangeStatsBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiChangeStatsBlueprint[[:>:]];Change::ApiChangeStatsBlueprint;g"
  grep --include=\*.rb -rlw "Itil::ChangeFilterBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ChangeFilterBlueprint[[:>:]];Change::ChangeFilterBlueprint;g"
done

#---------------------------------Rubocop------------------------------------------------------------------
# TODO: Enable rubocop later
#for blueprint in "${blueprints[@]}"; do
#  rubocop --config .rubocop_custom.yml -a "${COMPONENT_BLUEPRINT_PATH}/${blueprint}_blueprint.rb"
#done
#
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_API_CONTROLLERS_PATH}/cab_meetings_controller.rb"
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_API_CONTROLLERS_PATH}/change_windows_controller.rb"
#
#for drop in "${drops[@]}"; do
#  rubocop --config .rubocop_custom.yml -a "${COMPONENT_DROP_PATH}/${drop}_drop.rb"
#done
#
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_WORKER_PATH}/recurrence_window.rb"
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_LIB_PATH}/api_change_window_constants.rb"
#
#for file in "${test_helpers[@]}"; do
#  rubocop --config .rubocop_custom.yml -a "${COMPONENT_TEST_HELPER_PATH}/${file}_test_helper.rb"
#done
#
#for model in "${spec_models[@]}"; do
#  rubocop --config .rubocop_custom.yml  --only Style/FrozenStringLiteralComment -a "${COMPONENT_SPEC_MODEL_PATH}/${model}_spec.rb"
#done
#
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_SPEC_PATH}/changes_controller_spec.rb"
#
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_API_CONTROLLERS_PATH}/change_notes_controller.rb"
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_API_CONTROLLERS_PATH}/change_tasks_controller.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/app/helpers/change/changes_helper.rb"
#---------------------------------Git add------------------------------------------------------------------
git add $COMPONENT_PATH

#---------------------------------The End------------------------------------------------------------------
