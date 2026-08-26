#!/bin/bash


COMPONENT_NAME="task"
readonly COMPONENT_NAME


NAMESPACE="itil"
readonly NAMESPACE


COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH


# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create task component
echo "Create ${COMPONENT_NAME} component in ${COMPONENT_PATH}"
rails g custom_engine $COMPONENT_NAME --namespace $NAMESPACE


# Entering in component directory
cd ${COMPONENT_PATH} || exit


# Update gemspec
sed -i '' 's/4.2.11.1/4.2.11.3/; s/AuthorName/Francis Moses/; s/firstname.lastname/francis.moses/' "${COMPONENT_NAME}.gemspec"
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
ITIL_COMPONENT_MODELS_PATH="components/itil/${APP_MODELS_PATH}"
readonly ITIL_COMPONENT_MODELS_PATH
mkdir -p "${COMPONENT_MODELS_PATH}"


# Declare model files to be moved from $APP_MODELS_PATH
declare -a task_models=("it_task_field_data" "it_task_form" "it_task_form_field" "it_task_form_field_choice" "it_task_text_field_data" )
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${task_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done


mv -v "components/itil/app/models/itil/it_task_states.rb" "${COMPONENT_MODELS_PATH}"


mv -v "${ITIL_COMPONENT_MODELS_PATH}/it_task.rb" "${COMPONENT_MODELS_PATH}"


#---Move filters---
mkdir -p "${COMPONENT_MODELS_PATH}/filters"
mv -v "${ITIL_COMPONENT_MODELS_PATH}/filters/custom_it_task_filter.rb" "${COMPONENT_MODELS_PATH}/filters"


#--concerns---
mkdir -p "${COMPONENT_PATH}/app/controllers/concerns/itil"
mv -v "components/itil/app/controllers/concerns/itil/api_tasks_concern.rb" "${COMPONENT_PATH}/app/controllers/concerns/itil"


mkdir -p "${COMPONENT_PATH}/app/controllers/concerns/task"
mv -v "api/app/controllers/concerns/it_task_fields_concern.rb" "${COMPONENT_PATH}/app/controllers/concerns/task"


#---------------------------------V1/V2 Controllers---------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"


API_CONTROLLERS_PATH="api/app/controllers/itil/"
readonly API_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/itil"
readonly COMPONENT_CONTROLLERS_PATH
TASK_APPLICATION_PATH="components/task/app/controllers/task"
readonly TASK_APPLICATION_PATH


mkdir -p "${COMPONENT_CONTROLLERS_PATH}"


mkdir -p "components/task/app/controllers/task"


mv -v "components/itil/app/controllers/itil/it_tasks_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"


# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
declare -a task_field_controllers=("problem_task_fields_controller" "change_task_fields_controller" "release_task_fields_controller")


# Move files from $APP_CONTROLLERS_PATH to $COMPONENT_CONTROLLERS_PATH
for controller in "${task_field_controllers[@]}"; do
  mv -v "${API_CONTROLLERS_PATH}${controller}.rb" "${COMPONENT_CONTROLLERS_PATH}"
done




# ----------------------------------------------------------------
# for task V2 controllers
mkdir -p "components/task/app/controllers/ticket"
mkdir -p "components/task/app/controllers/problem"
mkdir -p "components/task/app/controllers/change"
mkdir -p "components/task/app/controllers/release"
mkdir -p "components/task/app/controllers/project"


mv -v "components/ticket/app/controllers/ticket/tasks_controller.rb" "components/task/app/controllers/ticket"
mv -v "components/problem/app/controllers/problem/problem_tasks_controller.rb" "components/task/app/controllers/problem"
mv -v "components/change/app/controllers/change/change_tasks_controller.rb" "components/task/app/controllers/change"
mv -v "components/release/app/controllers/release/release_tasks_controller.rb" "components/task/app/controllers/release"
mv -v "app/controllers/project/tasks_controller.rb" "components/task/app/controllers/project"


mv -v "app/controllers/task_comments_controller.rb" "components/task/app/controllers/project"
mv -v "api/app/controllers/project/api_tasks_controller.rb" "components/task/app/controllers/project"




sed -i '' 's/Ticket::ApplicationController/Task::ApplicationController/;' "components/task/app/controllers/ticket/tasks_controller.rb"
sed -i '' 's/Problem::ApplicationController/Task::ApplicationController/;' "components/task/app/controllers/problem/problem_tasks_controller.rb"
sed -i '' 's/Change::ApplicationController/Task::ApplicationController/;' "components/task/app/controllers/change/change_tasks_controller.rb"
sed -i '' 's/Release::ApplicationController/Task::ApplicationController/;' "components/task/app/controllers/release/release_tasks_controller.rb"
sed -i '' 's/TaskCommentsController/Project::TaskCommentsController/;' "components/task/app/controllers/project/task_comments_controller.rb"
sed -i '' 's/ApiApplicationController/Task::ApplicationController/;' "components/task/app/controllers/project/api_tasks_controller.rb"
# -----------------------------------------------------------------------


mv -v "components/ticket/app/controllers/ticket/ticket_task_fields_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
# Move task application controller
mv -v "components/task/app/controllers/itil/task/application_controller.rb" "${TASK_APPLICATION_PATH}"


sed -i '' 's/module Itil::Task/module Task/;' "${TASK_APPLICATION_PATH}/application_controller.rb"
sed -i '' 's/ApiApplicationController/Task::ApplicationController/;' "${COMPONENT_CONTROLLERS_PATH}/problem_task_fields_controller.rb"
sed -i '' 's/ApiApplicationController/Task::ApplicationController/;' "${COMPONENT_CONTROLLERS_PATH}/change_task_fields_controller.rb"
sed -i '' 's/ApiApplicationController/Task::ApplicationController/;' "${COMPONENT_CONTROLLERS_PATH}/release_task_fields_controller.rb"
sed -i '' 's/Ticket::ApplicationController/Task::ApplicationController/;' "${COMPONENT_CONTROLLERS_PATH}/ticket_task_fields_controller.rb"
sed -i '' 's/Ticket::TicketTaskFieldsController/Itil::TicketTaskFieldsController/;' "${COMPONENT_CONTROLLERS_PATH}/ticket_task_fields_controller.rb"


grep --include=\*.rb -rlw "ItTaskFieldsConcern" "${COMPONENT_PATH}" | xargs sed -i '' "s;[[:<:]]ItTaskFieldsConcern[[:>:]];Task::ItTaskFieldsConcern;g"
#------------------------------------------------------------


#---------------------------------Views------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"
mkdir -p "${COMPONENT_PATH}/app/views/itil"
mkdir -p "${COMPONENT_PATH}/app/views/projects"
mkdir -p "${COMPONENT_PATH}/app/views/projects/tabs"


mv -v "components/itil/app/views/itil/it_tasks" "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/projects/_task_content_item.html.erb" "${COMPONENT_PATH}/app/views/projects"
mv -v "app/views/projects/_sidepane_task_tree_item.html.erb" "${COMPONENT_PATH}/app/views/projects"
mv -v "app/views/projects/_task_tree_item.html.erb" "${COMPONENT_PATH}/app/views/projects"
mv -v "app/views/projects/_task_tree_item_loader.rjs" "${COMPONENT_PATH}/app/views/projects"
mv -v "app/views/projects/_tasks_content.html.erb" "${COMPONENT_PATH}/app/views/projects"
mv -v "app/views/projects/tabs/_view_tasks.html.erb" "${COMPONENT_PATH}/app/views/projects/tabs"




#---------------------------------Config-----------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/archive/files/task/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"


echo "XXXXXXXXXXXXXXX------------------Need to handle this-----------------XXXXXXXXXXXXXXX"
sed -i '' "s;get '/load_my_tasks/:task_type' => 'it_tasks#view_my_tasks', as: :load_my_tasks; ;g" "components/itil/config/routes.rb"
sed -i '' "s;get '/my_tasks/:task_type' => 'it_tasks#my_tasks', as: :my_tasks; ;g" "components/itil/config/routes.rb"
# sed -i '' 's/get "/load_my_tasks/:task_type" => "it_tasks#view_my_tasks", as: :load_my_tasks/;' "components/itil/config/routes.rb"
# sed -i '' 's/get "/my_tasks/:task_type" => "it_tasks#my_tasks", as: :my_tasks/;' "components/itil/config/routes.rb"
# to delete lines
sed -i '' -e '40d;60d;164d;330,338d;363d;628d' "components/ticket/config/routes.rb"
sed -i '' -e '21d;115d' "components/problem/config/routes.rb"
sed -i '' -e '24d;158d' "components/change/config/routes.rb"
sed -i '' -e '21d;96d' "components/release/config/routes.rb"
sed -i '' -e '6d;36,53d' "config/routes/project.rb"
#sed -i '' -e '125,131d' "config/routes/api/routes.rb"


sed -i '' -e '55d;75d;87d' "components/ticket/config/privileges.rb"
sed -i '' -e '20,22d;41,43d;53d;71,73d' "components/problem/config/privileges.rb"
sed -i '' -e '33,35d;49,51d;64d;79,81d;91d' "components/change/config/privileges.rb"
sed -i '' -e '19,21d;35,37d;48d;60,62d;72d' "components/release/config/privileges.rb"
sed -i '' -e '411,415d' "config/itil_privileges.rb"
#---------------------------------Blueprints-------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"


COMPONENT_BLUEPRINT_ITIL_PATH="${COMPONENT_PATH}/app/blueprints/itil"
readonly COMPONENT_BLUEPRINT_ITIL_PATH
mkdir -p "${COMPONENT_BLUEPRINT_ITIL_PATH}"


declare -a task_blueprints=("it_task_field_choice" "it_task_form_field")


for blueprint in "${task_blueprints[@]}"; do
  mv -v "app/blueprints/itil/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_ITIL_PATH}"
done


mv -v "components/itil/app/blueprints/itil/it_task_blueprint.rb" "${COMPONENT_BLUEPRINT_ITIL_PATH}"


#---------------------------------Drops------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} drop files"


mkdir -p "${COMPONENT_PATH}/app/drops/itil"
mv -v "app/drops/itil/task_drop.rb" "${COMPONENT_PATH}/app/drops/itil"




#---------------------------------Lib-constants----------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"


mkdir -p "${COMPONENT_PATH}/lib/itil"
mkdir -p "${COMPONENT_PATH}/lib/it_task"
mkdir -p "${COMPONENT_PATH}/lib/form_service"


mv -v "components/itil/lib/it_task/filter.rb" "${COMPONENT_PATH}/lib/it_task"
mv -v "components/itil/lib/itil/task_change_integration_methods.rb" "${COMPONENT_PATH}/lib/itil"
mv -v "lib/form_service/it_task_fields.rb" "${COMPONENT_PATH}/lib/form_service"


# --validations


echo "processing validation files"
mkdir -p "components/task/app/validations/itil"
mv -v "api/app/validations/itil/api_tasks_filter_validation.rb" "components/task/app/validations/itil"
mv -v "api/app/validations/itil/api_tasks_validation.rb" "components/task/app/validations/itil"


# -- helpers
echo "processing helper files"
mkdir -p "components/task/app/hepers/itil"
mkdir -p "components/task/app/hepers/project"
mv -v "app/helpers/itil/it_tasks_data_helper.rb" "components/task/app/hepers/itil"
mv -v "app/helpers/itil/it_tasks_helper.rb" "components/task/app/hepers/itil"
mv -v "app/helpers/project/tasks_helper.rb" "components/task/app/hepers/project"


# -- workers


echo "processing worker files"
mkdir -p "components/task/app/workers/itil"
mv -v "app/workers/itil/task_remainder_sidekiq.rb" "components/task/app/workers/itil"


echo "processing migration files"
mkdir -p "components/task/app/db/migrate"
mv -v "components/itil/db/migrate/20220613015225_create_itil_task_states.rb" "components/task/app/db/migrate"


#---------------------------------Rspec------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"
#--controller--
COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/itil"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}"


mv -v "components/itil/spec/controllers/itil/it_tasks_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
mv -v "spec/controllers/projects_task_comments_controller_spec.rb" "${COMPONENT_PATH}/spec/controllers"
sed -i '' 's/TaskCommentsController/Project::TaskCommentsController/;' "${COMPONENT_PATH}/spec/controllers/projects_task_comments_controller_spec.rb"


#--models--
COMPONENT_SPEC_MODEL_PATH="${COMPONENT_PATH}/spec/models/itil"
readonly COMPONENT_SPEC_MODEL_PATH
mkdir -p "${COMPONENT_SPEC_MODEL_PATH}"
mv -v "components/itil/spec/models/itil/it_task_spec.rb" "${COMPONENT_SPEC_MODEL_PATH}"
sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_MODEL_PATH}/it_task_spec.rb"




#---------------------------------Minitest---------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"


#--test_helper.rb--
sed -i '' 's/module Itil::Task/module Task/;' "${COMPONENT_PATH}/test/test_helper.rb"


COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/itil"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"


mkdir -p "${COMPONENT_PATH}/test/controllers/ticket"
mkdir -p "${COMPONENT_PATH}/test/controllers/problem"
mkdir -p "${COMPONENT_PATH}/test/controllers/change"
mkdir -p "${COMPONENT_PATH}/test/controllers/release"




mv -v "components/ticket/test/controllers/ticket/tasks_controller_test.rb" "${COMPONENT_PATH}/test/controllers/ticket"
mv -v "components/problem/test/controllers/problem/problem_tasks_controller_test.rb" "${COMPONENT_PATH}/test/controllers/problem"
mv -v "components/change/test/controllers/change/change_tasks_controller_test.rb" "${COMPONENT_PATH}/test/controllers/change"


sed -i '' 's/Ticket::TestCase/Task::TestCase/;' "components/task/test/controllers/ticket/tasks_controller_test.rb"
sed -i '' 's/Ticket::TestCase/Task::TestCase/;' "components/task/test/controllers/problem/problem_tasks_controller_test.rb"
sed -i '' 's/Ticket::TestCase/Task::TestCase/;' "components/task/test/controllers/change/change_tasks_controller_test.rb"


declare -a test_controllers=("problem_task_fields" "change_task_fields")
for file in "${test_controllers[@]}"; do
  mv -v "test/api/functional/itil/${file}_controller_test.rb" "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
  sed -i '' 's/ActionController::TestCase/Task::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
done


mv -v "components/itil/test/controllers/itil/it_tasks_controller_test.rb" "${COMPONENT_TEST_PATH}"
sed -i '' 's/Itil::TestCase/Task::TestCase/;' "${COMPONENT_TEST_PATH}/it_tasks_controller_test.rb"


mv -v "components/ticket/test/controllers/ticket/ticket_task_fields_controller_test.rb" "${COMPONENT_TEST_PATH}"
sed -i '' 's/Ticket::TestCase/Task::TestCase/;' "${COMPONENT_TEST_PATH}/ticket_task_fields_controller_test.rb"
sed -i '' 's/Ticket::TicketTaskFieldsControllerTest/Itil::TicketTaskFieldsControllerTest/;' "${COMPONENT_TEST_PATH}/ticket_task_fields_controller_test.rb"



git add $COMPONENT_PATH








echo "Things to do ############################# "
#sed -i '' "s;require "spec_helper";require_relative '../../spec_helper';g" "${COMPONENT_SPEC_MODEL_PATH}/it_task_spec.rb"