#!/bin/bash

COMPONENT_NAME="problem"
readonly COMPONENT_NAME

NAMESPACE="itil"
readonly NAMESPACE

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create problem component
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

#---------------------------------Models-----------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Model Files"
APP_MODELS_PATH="app/models/itil"
readonly APP_MODELS_PATH
COMPONENT_MODELS_PATH="${COMPONENT_PATH}/app/models/itil"
readonly COMPONENT_MODELS_PATH
mkdir -p "${COMPONENT_MODELS_PATH}"

# Declare model files to be moved from $APP_MODELS_PATH
declare -a problem_models=("problem" "problem_cause" "problem_impact" "problem_symptom" "problem_state" "problem_cust_field" "problem_article")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${problem_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done

#---Move itil/problem dir---
mv -v "${APP_MODELS_PATH}/problem" "${COMPONENT_MODELS_PATH}"

#---Move filters---
mkdir -p "${COMPONENT_MODELS_PATH}/filters"
mv -v "${APP_MODELS_PATH}/filters/custom_problem_filter.rb" "${COMPONENT_MODELS_PATH}/filters"

#--concerns---
mkdir -p "${COMPONENT_PATH}/app/models/concerns/problem"
mv -v "app/models/concerns/itil/problem_planning.rb" "${COMPONENT_PATH}/app/models/concerns/problem"

grep --include=\*.rb -rlw "Concerns::Itil::ProblemPlanning" "${COMPONENT_PATH}" | xargs sed -i '' "s;[[:<:]]Concerns::Itil::ProblemPlanning[[:>:]];Problem::ProblemPlanning;g"

#---------------------------------V1 Controllers---------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"

APP_CONTROLLERS_PATH="app/controllers/itil/"
readonly APP_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/itil"
readonly COMPONENT_CONTROLLERS_PATH

mkdir -p "${COMPONENT_CONTROLLERS_PATH}"

# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
declare -a problem_controllers=("problems")

# Move files from $APP_CONTROLLERS_PATH to $COMPONENT_CONTROLLERS_PATH
for controller in "${problem_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
done

#---------------------------------Views------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"
mkdir -p "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/problems" "${COMPONENT_PATH}/app/views/itil"

#---------------------------------Config-----------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/files/problem/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------Application Controller-------------------------------------------------
echo "Processing ${COMPONENT_NAME} application_controller"
COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/problem"
readonly COMPONENT_API_CONTROLLERS_PATH

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}"
mv -v "${COMPONENT_CONTROLLERS_PATH}/problem/application_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
sed -i '' 's/module Itil::Problem/module Problem/;' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

#---------------------------------API-Controllers--------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API controllers"
declare -a api_controllers=("api_problems" "api_problem_notes" "api_problem_tasks")

for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/itil/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
done

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_problems_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/problems_controller.rb"
sed -i '' 's/Itil::ApiProblemsController/Problem::ProblemsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/problems_controller.rb"

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_problem_notes_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/problem_notes_controller.rb"
sed -i '' 's/Itil::ApiProblemNotesController/Problem::ProblemNotesController/;' "${COMPONENT_API_CONTROLLERS_PATH}/problem_notes_controller.rb"
sed -i '' 's/:api_problem_note/:problem_note/;' "${COMPONENT_API_CONTROLLERS_PATH}/problem_notes_controller.rb"

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_problem_tasks_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/problem_tasks_controller.rb"
sed -i '' 's/Itil::ApiProblemTasksController/Problem::ProblemTasksController/;' "${COMPONENT_API_CONTROLLERS_PATH}/problem_tasks_controller.rb"
sed -i '' 's/:api_problem_task/:problem_task/;' "${COMPONENT_API_CONTROLLERS_PATH}/problem_tasks_controller.rb"

mv -v "api/app/controllers/problem_personalised_columns_views_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/personalised_columns_views_controller.rb"

#---------------------------------Blueprints-------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"

COMPONENT_BLUEPRINT_ITIL_PATH="${COMPONENT_PATH}/app/blueprints/itil"
readonly COMPONENT_BLUEPRINT_ITIL_PATH
mkdir -p "${COMPONENT_BLUEPRINT_ITIL_PATH}"
# TODO: Move to `Problem` namespace
mv -v "app/blueprints/itil/problem_blueprint.rb" "${COMPONENT_BLUEPRINT_ITIL_PATH}"

#---------------------------------Lib-constants----------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"

mkdir -p "${COMPONENT_PATH}/lib/itil/problem"

# TODO: Move to `Problem` namespace
mv -v "lib/itil/problem_constants.rb" "${COMPONENT_PATH}/lib/itil"
mv -v "lib/itil/problem/filter.rb" "${COMPONENT_PATH}/lib/itil/problem"

COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib/problem"
readonly COMPONENT_LIB_PATH

mv "lib/problem_closure_rules_util.rb" "${COMPONENT_LIB_PATH}/closure_rules_util.rb"

#---------------------------------Helpers----------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} helper files"
COMPONENT_HELPER_PATH="${COMPONENT_PATH}/app/helpers/problem"
readonly COMPONENT_HELPER_PATH
mkdir -p "${COMPONENT_HELPER_PATH}"
mv -v "app/helpers/itil/problems_helper.rb" "${COMPONENT_HELPER_PATH}"

sed -i '' '/helper AutocompleteHelper/ i\
  \  helper Itil::ProblemsHelper
  ' "${COMPONENT_CONTROLLERS_PATH}/problems_controller.rb"

#---------------------------------Validations------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} validation files"
mkdir -p "${COMPONENT_PATH}/app/validations/itil"
# TODO: Move to `Problem` namespace
mv -v "api/app/validations/itil/api_problem_validation.rb" "${COMPONENT_PATH}/app/validations/itil"

#---------------------------------Drops------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} drop files"

mkdir -p "${COMPONENT_PATH}/app/drops/problem"
mv -v "app/drops/itil/problem_drop.rb" "${COMPONENT_PATH}/app/drops/problem"

#---------------------------------Rspec------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"
#--controller--
COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/itil"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}"

mv -v "spec/controllers/itil/problems_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_PATH}/problems_controller_spec.rb"

#--models--
COMPONENT_SPEC_MODEL_PATH="${COMPONENT_PATH}/spec/models/itil"
readonly COMPONENT_SPEC_MODEL_PATH
mkdir -p "${COMPONENT_SPEC_MODEL_PATH}"

declare -a spec_models=("problem" "problem_cause" "problem_symptom" "problem_article")
for model in "${spec_models[@]}"; do
  mv -v "spec/models/itil/${model}_spec.rb" "${COMPONENT_SPEC_MODEL_PATH}"
  sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_MODEL_PATH}/${model}_spec.rb"
done

#--factories--
mkdir -p "${COMPONENT_PATH}/spec/factories/itil"
mv -v "spec/factories/itil/problem.rb" "${COMPONENT_PATH}/spec/factories/itil"

cp "scripts/files/${COMPONENT_NAME}/engine.rb" "${COMPONENT_PATH}/lib/${COMPONENT_NAME}/engine.rb"

#---------------------------------Minitest---------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"

#--test_helper.rb--
sed -i '' 's/module Itil::Problem/module Problem/;' "${COMPONENT_PATH}/test/test_helper.rb"

COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/problem"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"

declare -a test_controllers=("problems" "problem_notes" "problem_tasks")
for file in "${test_controllers[@]}"; do
  mv "test/api/functional/itil/api_${file}_controller_test.rb" "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
  sed -i '' 's/ActionController::TestCase/Problem::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
done

sed -i '' "s/api_problem/problem/g; s;api/app/controllers/itil/problems_controller.rb;${COMPONENT_API_CONTROLLERS_PATH}/problems_controller.rb;g" "${COMPONENT_TEST_PATH}/problems_controller_test.rb"
sed -i '' "s;api/app/controllers/itil/problem_notes_controller.rb;${COMPONENT_API_CONTROLLERS_PATH}/problem_notes_controller.rb;" "${COMPONENT_TEST_PATH}/problem_notes_controller_test.rb"
sed -i '' 's;api_problem_task;problem_task;' "${COMPONENT_TEST_PATH}/problem_tasks_controller_test.rb"


#----------------------Replace Lib, Helper, Validation etc. names----------------------------------------
declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components")
for directory in "${directories[@]}"; do
  echo "Replacing ${COMPONENT_NAME} lib names in ${directory}"
  # Controller
  grep --include=\*.rb -rlw "ProblemPersonalisedColumnsViewsController" "$directory" | xargs sed -i '' "s;[[:<:]]ProblemPersonalisedColumnsViewsController[[:>:]];Problem::PersonalisedColumnsViewsController;g"

  # Lib
  grep --include=\*.rb -rlw "ProblemClosureRulesUtil" "$directory" | xargs sed -i '' "s;[[:<:]]ProblemClosureRulesUtil[[:>:]];Problem::ClosureRulesUtil;g"

  # Helpers
  grep --include=\*.{rb,erb} -rlw "Itil::ProblemsHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProblemsHelper[[:>:]];Problem::ProblemsHelper;g"

  # Drops
  grep --include=\*.rb -rlw "Itil::ProblemDrop" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProblemDrop[[:>:]];Problem::ProblemDrop;g"

  # Tests
  grep --include=\*.rb -rlw "Itil::ApiProblemsControllerTest" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiProblemsControllerTest[[:>:]];Problem::ProblemsControllerTest;g"
  grep --include=\*.rb -rlw "Itil::ApiProblemNotesControllerTest" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiProblemNotesControllerTest[[:>:]];Problem::ProblemNotesControllerTest;g"
  grep --include=\*.rb -rlw "Itil::ApiProblemTasksControllerTest" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiProblemTasksControllerTest[[:>:]];Problem::ProblemTasksControllerTest;g"
done

#---------------------------------Rubocop----------------------------------------------------------------
# TODO: Enable rubocop later
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/app/drops/problem/problem_drop.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/app/helpers/problem/problems_helper.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/app/models/concerns/problem/problem_planning.rb"
#rubocop --config .rubocop_custom.yml -a "${COMPONENT_PATH}/config/privileges.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/spec/controllers/itil/problems_controller_spec.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/spec/models/itil/problem_article_spec.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/spec/models/itil/problem_cause_spec.rb"
#rubocop --config .rubocop_custom.yml --only Style/FrozenStringLiteralComment -a "${COMPONENT_PATH}/spec/models/itil/problem_symptom_spec.rb"

#---------------------------------Git add----------------------------------------------------------------
git add $COMPONENT_PATH

#---------------------------------The End----------------------------------------------------------------
