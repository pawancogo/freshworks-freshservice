#!/bin/bash

COMPONENT_NAME="release"
readonly COMPONENT_NAME

NAMESPACE="itil"
readonly NAMESPACE

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create release component
echo "Create ${COMPONENT_NAME} component in ${COMPONENT_PATH}"
rails g custom_engine $COMPONENT_NAME --namespace $NAMESPACE

# Entering in component directory
cd ${COMPONENT_PATH} || exit
# Update gemspec
sed -i '' 's/4.2.11.1/4.2.11.3/; s/AuthorName/Mohamed Ibrahim/; s/firstname.lastname/mohamed.ibrahim/' "${COMPONENT_NAME}.gemspec"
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
declare -a release_models=("release" "build_plan" "test_plan" "release_state" "release_cust_field")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${release_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done

#---Move filters---
mkdir -p "${COMPONENT_MODELS_PATH}/filters"
mv -v "${APP_MODELS_PATH}/filters/custom_release_filter.rb" "${COMPONENT_MODELS_PATH}/filters"

#--concerns---
mkdir -p "${COMPONENT_PATH}/app/models/concerns/release"
mv -v "app/models/concerns/itil/release_planning.rb" "${COMPONENT_PATH}/app/models/concerns/release"

grep --include=\*.rb -rlw "Concerns::Itil::ReleasePlanning" "${COMPONENT_PATH}" | xargs sed -i '' "s;[[:<:]]Concerns::Itil::ReleasePlanning[[:>:]];Release::ReleasePlanning;g"

#---------------------------------V1 Controllers---------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"

APP_CONTROLLERS_PATH="app/controllers/itil/"
readonly APP_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/itil"
readonly COMPONENT_CONTROLLERS_PATH

mkdir -p "${COMPONENT_CONTROLLERS_PATH}"

# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
declare -a release_controllers=("releases")

# Move files from $APP_CONTROLLERS_PATH to $COMPONENT_CONTROLLERS_PATH
for controller in "${release_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
done

#---------------------------------Views------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"
mkdir -p "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/releases" "${COMPONENT_PATH}/app/views/itil"

#---------------------------------Config------------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/files/release/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------Application Controller-------------------------------------------------
echo "Processing ${COMPONENT_NAME} application_controller"
COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/release"
readonly COMPONENT_API_CONTROLLERS_PATH

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}"
mv -v "${COMPONENT_CONTROLLERS_PATH}/release/application_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
sed -i '' 's/module Itil::Release/module Release/;' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

#---------------------------------API-Controllers--------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API controllers"
declare -a api_controllers=("api_releases" "api_release_notes" "api_release_tasks")

for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/itil/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
done

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_releases_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/releases_controller.rb"
sed -i '' 's/Itil::ApiReleasesController/Release::ReleasesController/;' "${COMPONENT_API_CONTROLLERS_PATH}/releases_controller.rb"

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_release_notes_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/release_notes_controller.rb"
sed -i '' 's/Itil::ApiReleaseNotesController/Release::ReleaseNotesController/;' "${COMPONENT_API_CONTROLLERS_PATH}/release_notes_controller.rb"
sed -i '' 's/:api_release_note/:release_note/;' "${COMPONENT_API_CONTROLLERS_PATH}/release_notes_controller.rb"

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_release_tasks_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/release_tasks_controller.rb"
sed -i '' 's/Itil::ApiReleaseTasksController/Release::ReleaseTasksController/;' "${COMPONENT_API_CONTROLLERS_PATH}/release_tasks_controller.rb"
sed -i '' 's/:api_release_task/:release_task/;' "${COMPONENT_API_CONTROLLERS_PATH}/release_tasks_controller.rb"

mv -v "api/app/controllers/release_personalised_columns_views_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/personalised_columns_views_controller.rb"
#---------------------------------Blueprints-------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"

COMPONENT_BLUEPRINT_ITIL_PATH="${COMPONENT_PATH}/app/blueprints/itil"
readonly COMPONENT_BLUEPRINT_ITIL_PATH
mkdir -p "${COMPONENT_BLUEPRINT_ITIL_PATH}"
# TODO: Move to `Release` namespace
declare -a blueprints=("release" "api_release_stats")
for blueprint in "${blueprints[@]}"; do
  mv -v "app/blueprints/itil/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_ITIL_PATH}/"
done

mkdir -p "${COMPONENT_PATH}/app/blueprints/release"
mv "${COMPONENT_BLUEPRINT_ITIL_PATH}/api_release_stats_blueprint.rb" "${COMPONENT_PATH}/app/blueprints/release/release_stats_blueprint.rb"

#---------------------------------Lib-constants----------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"

mkdir -p "${COMPONENT_PATH}/lib/itil/release"

# TODO: Move to `Release` namespace
mv -v "lib/itil/release_constants.rb" "${COMPONENT_PATH}/lib/itil"
mv -v "lib/itil/release/filter.rb" "${COMPONENT_PATH}/lib/itil/release"

#---------------------------------Helpers----------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} helper files"
COMPONENT_HELPER_PATH="${COMPONENT_PATH}/app/helpers/release"
readonly COMPONENT_HELPER_PATH
mkdir -p "${COMPONENT_HELPER_PATH}"
mv -v "app/helpers/itil/releases_helper.rb" "${COMPONENT_HELPER_PATH}"

sed -i '' '/helper AutocompleteHelper/ i\
  \  helper Itil::ReleasesHelper
  ' "${COMPONENT_CONTROLLERS_PATH}/releases_controller.rb"

#---------------------------------Validations------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} validation files"
mkdir -p "${COMPONENT_PATH}/app/validations/itil"
# TODO: Move to `Release` namespace
mv -v "api/app/validations/itil/api_release_validation.rb" "${COMPONENT_PATH}/app/validations/itil"

#---------------------------------Drops------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} drop files"

mkdir -p "${COMPONENT_PATH}/app/drops/release"
mv -v "app/drops/itil/release_drop.rb" "${COMPONENT_PATH}/app/drops/release"

#---------------------------------Rspec------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"
#--controller--
COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/itil"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}"

mv -v "spec/controllers/itil/releases_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_PATH}/releases_controller_spec.rb"

#--models--
COMPONENT_SPEC_MODEL_PATH="${COMPONENT_PATH}/spec/models/itil"
readonly COMPONENT_SPEC_MODEL_PATH
mkdir -p "${COMPONENT_SPEC_MODEL_PATH}"

declare -a spec_models=("release" "build_plan" "test_plan")
for model in "${spec_models[@]}"; do
  mv -v "spec/models/itil/${model}_spec.rb" "${COMPONENT_SPEC_MODEL_PATH}"
  sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_MODEL_PATH}/${model}_spec.rb"
done

#---------------------------------Minitest---------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"

#--test_helper.rb--
sed -i '' 's/module Itil::Release/module Release/;' "${COMPONENT_PATH}/test/test_helper.rb"

COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/release"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"

declare -a test_controllers=("releases")
for file in "${test_controllers[@]}"; do
  mv "test/api/functional/itil/api_${file}_controller_test.rb" "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
  sed -i '' 's/ActionController::TestCase/Release::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
done

sed -i '' 's;api/app/controllers/itil/api_releases_controller.rb;components/release/app/controllers/release/releases_controller.rb;g' "${COMPONENT_TEST_PATH}/releases_controller_test.rb"

#----------------------Replace Lib, Helper, Validation etc. names----------------------------------------
declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components")
for directory in "${directories[@]}"; do
  echo "Replacing ${COMPONENT_NAME} lib names in ${directory}"
  # Controller
  grep --include=\*.rb -rlw "ReleasePersonalisedColumnsViewsController" "$directory" | xargs sed -i '' "s;[[:<:]]ReleasePersonalisedColumnsViewsController[[:>:]];Release::PersonalisedColumnsViewsController;g"

  # Helpers
  grep --include=\*.{rb,erb} -rlw "Itil::ReleasesHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ReleasesHelper[[:>:]];Release::ReleasesHelper;g"

  # Drops
  grep --include=\*.rb -rlw "Itil::ReleaseDrop" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ReleaseDrop[[:>:]];Release::ReleaseDrop;g"

  # Blueprints
  grep --include=\*.rb -rlw "Itil::ApiReleaseStatsBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiReleaseStatsBlueprint[[:>:]];Release::ReleaseStatsBlueprint;g"

  # Tests
  grep --include=\*.rb -rlw "Itil::ApiReleasesControllerTest" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiReleasesControllerTest[[:>:]];Release::ReleasesControllerTest;g"
done

#---------------------------------Rubocop----------------------------------------------------------------
# TODO: Enable rubocop later
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/app/drops/release/release_drop.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/app/helpers/release/releases_helper.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/app/models/concerns/release/release_planning.rb"
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_PATH}/config/privileges.rb"
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_PATH}/config/routes.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/spec/controllers/itil/releases_controller_spec.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/spec/models/itil/build_plan_spec.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/spec/models/itil/release_spec.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/spec/models/itil/test_plan_spec.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment,Layout/EmptyLinesAroundClassBody,Layout/TrailingWhitespace -a "${COMPONENT_API_CONTROLLERS_PATH}/release_notes_controller.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_API_CONTROLLERS_PATH}/release_tasks_controller.rb"


#---------------------------------Git add----------------------------------------------------------------
git add $COMPONENT_PATH

#---------------------------------The End----------------------------------------------------------------
