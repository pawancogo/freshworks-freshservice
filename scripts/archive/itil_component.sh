#!/bin/bash

COMPONENT_NAME="itil"
readonly COMPONENT_NAME

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create itil component
echo "Create ${COMPONENT_NAME} component in ${COMPONENT_PATH}"
rails g custom_engine $COMPONENT_NAME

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
declare -a itil_models=("it_task" "note" "time_sheet")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${itil_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done

mkdir -p "${COMPONENT_MODELS_PATH}/filters"
mv -v "${APP_MODELS_PATH}/filters/itil_filter.rb" "${COMPONENT_MODELS_PATH}/filters/"

#---------------------------------V1 Controllers---------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"

APP_CONTROLLERS_PATH="app/controllers/itil/"
readonly APP_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/itil"
readonly COMPONENT_CONTROLLERS_PATH

mkdir -p "${COMPONENT_CONTROLLERS_PATH}"

# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
declare -a itil_controllers=("it_tasks" "notes" "planning" "time_sheets" "link_modules")
# Move files from $APP_CONTROLLERS_PATH to $COMPONENT_CONTROLLERS_PATH
for controller in "${itil_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
done

#---------------------------------Views------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"
mkdir -p "${COMPONENT_PATH}/app/views/itil"

declare -a itil_views=("it_tasks" "notes" "time_sheets")
for view in "${itil_views[@]}"; do
  mv -v "app/views/itil/${view}" "${COMPONENT_PATH}/app/views/itil"
done

#---------------------------------Config-----------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/files/itil/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------API-Controllers--------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API controllers"
COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/itil"
readonly COMPONENT_API_CONTROLLERS_PATH

declare -a api_controllers=("api_itil" "api_notes" "api_tasks" "time_entries")
for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/itil/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
  sed -i '' 's/ApiApplicationController/Itil::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
done

mv -v "api/app/controllers/itil_column_views_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/column_views_controller.rb"
#---------------------------------Blueprints-------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"

COMPONENT_BLUEPRINT_ITIL_PATH="${COMPONENT_PATH}/app/blueprints/itil"
readonly COMPONENT_BLUEPRINT_ITIL_PATH
mkdir -p "${COMPONENT_BLUEPRINT_ITIL_PATH}"

declare -a blueprints=("it_task" "note" "planning")
for blueprint in "${blueprints[@]}"; do
  mv -v "app/blueprints/itil/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_ITIL_PATH}/"
done

#---------------------------------Lib-constants----------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"

COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib/itil"
mkdir -p "${COMPONENT_LIB_PATH}/search"

declare -a libs=("api_common_methods" "freeze_change_planning" "itil_controller_methods" "itil_filter_controller_methods" "note_actions" "pcr" "prob_change_rel_filter_methods" "state_transition_utils" "task_change_integration_methods")
for lib in "${libs[@]}"; do
  mv -v "lib/itil/${lib}.rb" "${COMPONENT_LIB_PATH}"
done

mv -v "lib/itil/search/itil_search.rb" "${COMPONENT_LIB_PATH}/search/"
mkdir -p "${COMPONENT_PATH}/app/constants/itil"
mv -v "api/app/constants/itil/api_itil_constants.rb" "${COMPONENT_PATH}/app/constants/itil"
mv -v "api/app/constants/itil/api_problem_constants.rb" "${COMPONENT_PATH}/app/constants/itil"
mv -v "api/app/constants/itil/api_child_object_constants.rb" "${COMPONENT_PATH}/app/constants/itil"

mv "api/lib/itil_api_controller_methods.rb" "${COMPONENT_LIB_PATH}/api_controller_methods.rb"
mv "api/lib/itil_table_view_methods.rb" "${COMPONENT_LIB_PATH}/table_view_methods.rb"
mv "lib/api_child_object_helper.rb" "${COMPONENT_LIB_PATH}/api_child_object_helper.rb"

#---------------------------------Rspec------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"
#--controller--
COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/itil"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}"

declare -a spec_controllers=("it_tasks" "notes" "planning" "time_sheets" "link_modules")
for file in "${spec_controllers[@]}"; do
  mv -v "spec/controllers/itil/${file}_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
  sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_PATH}/${file}_controller_spec.rb"
done

#--models--
COMPONENT_SPEC_MODEL_PATH="${COMPONENT_PATH}/spec/models/itil"
readonly COMPONENT_SPEC_MODEL_PATH
mkdir -p "${COMPONENT_SPEC_MODEL_PATH}"

declare -a spec_models=("it_task" "note")
for model in "${spec_models[@]}"; do
  mv -v "spec/models/itil/${model}_spec.rb" "${COMPONENT_SPEC_MODEL_PATH}"
  sed -i '' "s;require 'spec_helper';require_relative '../../spec_helper';g" "${COMPONENT_SPEC_MODEL_PATH}/${model}_spec.rb"
done

#----------------------Replace Lib, Helper, Validation etc. names----------------------------------------
declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components")
for directory in "${directories[@]}"; do
  echo "Replacing ${COMPONENT_NAME} lib names in ${directory}"
  # Controller
  grep --include=\*.rb -rlw "ItilColumnViewsController" "$directory" | xargs sed -i '' "s;[[:<:]]ItilColumnViewsController[[:>:]];Itil::ColumnViewsController;g"

  # Lib
  grep --include=\*.rb -rlw "ItilApiControllerMethods" "$directory" | xargs sed -i '' "s;[[:<:]]ItilApiControllerMethods[[:>:]];Itil::ApiControllerMethods;g"
  grep --include=\*.rb -rlw "ItilTableViewMethods" "$directory" | xargs sed -i '' "s;[[:<:]]ItilTableViewMethods[[:>:]];Itil::TableViewMethods;g"
  grep --include=\*.rb -rlw "ApiChildObjectHelper" "$directory" | xargs sed -i '' "s;[[:<:]]ApiChildObjectHelper[[:>:]];Itil::ApiChildObjectHelper;g"
  grep --include=\*.rb -rlw "Itil::#{mod.camelize}Drop" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::#{mod.camelize}Drop[[:>:]];#{mod.camelize}::#{mod.camelize}Drop;g"
done

#---------------------------------Itil Refactoring-------------------------------------------------------

COMPONENT_CONTROLLER_CONCERN_PATH="${COMPONENT_PATH}/app/controllers/concerns/itil"
readonly COMPONENT_CONTROLLERS_PATH
mkdir -p "${COMPONENT_CONTROLLER_CONCERN_PATH}"

#-----Start-----Itil::ApiControllerConcern----------
cp -v scripts/files/itil/api_controller_concern.rb "${COMPONENT_CONTROLLER_CONCERN_PATH}"

# Problem Component
sed -i '' "s;Itil::ApiItilController;Problem::ApplicationController;g" components/problem/app/controllers/problem/problems_controller.rb
sed -i '' '/[[:<:]]Problem::ProblemsController[[:>:]]/ a\
  \  include Itil::ApiControllerConcern
  ' components/problem/app/controllers/problem/problems_controller.rb

# Change Component
sed -i '' "s;Itil::ApiItilController;Change::ApplicationController;g" components/change/app/controllers/change/changes_controller.rb
sed -i '' '/[[:<:]]Change::ChangesController[[:>:]]/ a\
  \  include Itil::ApiControllerConcern
  ' components/change/app/controllers/change/changes_controller.rb

# Release Component
sed -i '' "s;Itil::ApiItilController;Release::ApplicationController;g" components/release/app/controllers/release/releases_controller.rb
sed -i '' '/[[:<:]]Release::ReleasesController[[:>:]]/ a\
  \  include Itil::ApiControllerConcern
  ' components/release/app/controllers/release/releases_controller.rb

rm "${COMPONENT_CONTROLLERS_PATH}/api_itil_controller.rb"
#------End------Itil::ApiControllerConcern----------

#-----Start-----Itil::ApiNotesConcern----------
cp -v scripts/files/itil/api_notes_concern.rb "${COMPONENT_CONTROLLER_CONCERN_PATH}"

# Problem Component
sed -i '' "s;Itil::ApiNotesController;Problem::ApplicationController;g" components/problem/app/controllers/problem/problem_notes_controller.rb
sed -i '' '/[[:<:]]Problem::ProblemNotesController[[:>:]]/ a\
  \  include Itil::ApiNotesConcern
  ' components/problem/app/controllers/problem/problem_notes_controller.rb

# Change Component
sed -i '' "s;Itil::ApiNotesController;Change::ApplicationController;g" components/change/app/controllers/change/change_notes_controller.rb
sed -i '' '/[[:<:]]Change::ChangeNotesController[[:>:]]/ a\
  \  include Itil::ApiNotesConcern
  ' components/change/app/controllers/change/change_notes_controller.rb

# Release Component
sed -i '' "s;Itil::ApiNotesController;Release::ApplicationController;g" components/release/app/controllers/release/release_notes_controller.rb
sed -i '' '/[[:<:]]Release::ReleaseNotesController[[:>:]]/ a\
  \  include Itil::ApiNotesConcern
  ' components/release/app/controllers/release/release_notes_controller.rb

rm "${COMPONENT_CONTROLLERS_PATH}/api_notes_controller.rb"
#------End------Itil::ApiNotesConcern----------

#-----Start-----Itil::ApiTasksConcern----------
cp -v scripts/files/itil/api_tasks_concern.rb "${COMPONENT_CONTROLLER_CONCERN_PATH}"

# Container App
sed -i '' "s;Itil::ApiTasksController;ApiApplicationController;g" api/app/controllers/itil/api_ticket_tasks_controller.rb
sed -i '' '/[[:<:]]Itil::ApiTicketTasksController[[:>:]]/ a\
  \  include Itil::ApiTasksConcern
  ' api/app/controllers/itil/api_ticket_tasks_controller.rb

# Problem Component
sed -i '' "s;Itil::ApiTasksController;Problem::ApplicationController;g" components/problem/app/controllers/problem/problem_tasks_controller.rb
sed -i '' '/[[:<:]]Problem::ProblemTasksController[[:>:]]/ a\
  \  include Itil::ApiTasksConcern
  ' components/problem/app/controllers/problem/problem_tasks_controller.rb

# Change Component
sed -i '' "s;Itil::ApiTasksController;Change::ApplicationController;g" components/change/app/controllers/change/change_tasks_controller.rb
sed -i '' '/[[:<:]]Change::ChangeTasksController[[:>:]]/ a\
  \  include Itil::ApiTasksConcern
  ' components/change/app/controllers/change/change_tasks_controller.rb

# Release Component
sed -i '' "s;Itil::ApiTasksController;Release::ApplicationController;g" components/release/app/controllers/release/release_tasks_controller.rb
sed -i '' '/[[:<:]]Release::ReleaseTasksController[[:>:]]/ a\
  \  include Itil::ApiTasksConcern
  ' components/release/app/controllers/release/release_tasks_controller.rb

rm "${COMPONENT_CONTROLLERS_PATH}/api_tasks_controller.rb"
#------End------Itil::ApiTasksConcern----------


#-----Start-----Itil::(Problem|Change|Release)Constants----------

#mv -v components/problem/lib/itil/problem_constants.rb components/problem/lib/problem/
#mv -v components/change/lib/itil/change_constants.rb components/change/lib/change/
#mv -v components/release/lib/itil/release_constants.rb components/release/lib/release
#
#declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components" "db")
#for directory in "${directories[@]}"; do
#  echo "Replacing Itil::(Problem|Change|Release)Constants lib names in ${directory}"
#
#  # Exact Match
#  grep --include=\*.{rb,erb,rjs} -rlw "Itil::ProblemConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProblemConstants[[:>:]];Problem::ProblemConstants;g"
#  grep --include=\*.{rb,erb,rjs} -rlw "Itil::ChangeConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ChangeConstants[[:>:]];Change::ChangeConstants;g"
#  grep --include=\*.{rb,erb,rjs} -rlw "Itil::ReleaseConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ReleaseConstants[[:>:]];Release::ReleaseConstants;g"
#
#  grep --include=\*.{rb,erb} -rlw 'Itil::#{mod.titleize}Constants' "$directory" | xargs sed -i '' 's;[[:<:]]Itil::#{mod.titleize}Constants[[:>:]];#{mod.classify}::#{mod.classify}Constants;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil::#{mod.titleize.singularize}Constants' "$directory" | xargs sed -i '' 's;[[:<:]]Itil::#{mod.titleize.singularize}Constants[[:>:]];#{mod.classify}::#{mod.classify}Constants;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil::#{cname.camelize}Constants' "$directory" | xargs sed -i '' 's;[[:<:]]Itil::#{cname.camelize}Constants[[:>:]];#{cname.classify}::#{cname.classify}Constants;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil::#{module_type.titleize}Constants' "$directory" | xargs sed -i '' 's;[[:<:]]Itil::#{module_type.titleize}Constants[[:>:]];#{module_type.classify}::#{module_type.classify}Constants;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil::#{module_name.capitalize}Constants' "$directory" | xargs sed -i '' 's;[[:<:]]Itil::#{module_name.capitalize}Constants[[:>:]];#{module_name.classify}::#{module_name.classify}Constants;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{mod_type}Constants")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{mod_type}Constants");"#{mod_type.classify}::#{mod_type.classify}Constants".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{mod.titleize}Constants")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{mod.titleize}Constants");"#{mod.classify}::#{mod.classify}Constants".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{mod.camelize}Constants")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{mod.camelize}Constants");"#{mod.classify}::#{mod.classify}Constants".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{mod.titleize.singularize}Constants")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{mod.titleize.singularize}Constants");"#{mod.classify}::#{mod.classify}Constants".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{item}Constants")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{item}Constants");"#{item.classify}::#{item.classify}Constants".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{cname.capitalize}Constants")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{cname.capitalize}Constants");"#{cname.classify}::#{cname.classify}Constants".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{cname.capitalize}Constants::PRIORITY_KEYS_BY_TOKEN")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{cname.capitalize}Constants::PRIORITY_KEYS_BY_TOKEN");"#{cname.classify}::#{cname.classify}Constants::PRIORITY_KEYS_BY_TOKEN".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{cname.camelize}Constants")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{cname.camelize}Constants");"#{cname.classify}::#{cname.classify}Constants".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{type.capitalize}Constants::PRIORITY_NAMES_BY_KEY")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{type.capitalize}Constants::PRIORITY_NAMES_BY_KEY");"#{type.classify}::#{type.classify}Constants::PRIORITY_NAMES_BY_KEY".constantize;g'
#  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{type.capitalize}Constants::IMPACT_NAMES_BY_KEY")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{type.capitalize}Constants::IMPACT_NAMES_BY_KEY");"#{type.classify}::#{type.classify}Constants::IMPACT_NAMES_BY_KEY".constantize;g'
#  grep --include=\*.{rb,erb} -rlw '#{self.model_class_name}Constants' "$directory" | xargs sed -i '' 's;#{self.model_class_name}Constants;#{self.model_class_name.demodulize}::#{self.model_class_name.demodulize}Constants;g'
#done

#-----End-----Itil::(Problem|Change|Release)Constants----------

#-----Start-----Itil::(Problem|Change|Release)::Filter----------

mv -v components/problem/lib/itil/problem/filter.rb components/problem/lib/problem
mv -v components/change/lib/itil/change/filter.rb components/change/lib/change
mv -v components/release/lib/itil/release/filter.rb components/release/lib/release

declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components" "db")

for directory in "${directories[@]}"; do
  echo "Replacing Itil::(Problem|Change|Release)::Filter lib names in ${directory}"

  # Exact Match
  grep --include=\*.{rb,erb,rjs} -rlw "Itil::Problem::Filter" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Problem::Filter[[:>:]];Problem::Filter;g"
  grep --include=\*.{rb,erb,rjs} -rlw "Itil::Change::Filter" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Change::Filter[[:>:]];Change::Filter;g"
  grep --include=\*.{rb,erb,rjs} -rlw "Itil::Release::Filter" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Release::Filter[[:>:]];Release::Filter;g"

  grep --include=\*.{rb,erb} -rlw 'Itil::#{mod.singularize.camelize}::Filter' "$directory" | xargs sed -i '' 's;[[:<:]]Itil::#{mod.singularize.camelize}::Filter[[:>:]];#{mod.classify}::Filter;g'

  grep --include=\*.{rb,erb} -rlw 'Itil.const_get(mod.titleize)::Filter' "$directory" | xargs sed -i '' 's;Itil.const_get(mod.titleize)::Filter;"#{mod.classify}::Filter".constantize;g'
  grep --include=\*.{rb,erb} -rlw 'Itil.const_get(cname.camelize)::Filter' "$directory" | xargs sed -i '' 's;Itil.const_get(cname.camelize)::Filter;"#{cname.classify}::Filter".constantize;g'
  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{@module_name_filter.to_s.camelize}")::Filter' "$directory" | xargs sed -i '' 's;Itil.const_get("#{@module_name_filter.to_s.camelize}")::Filter;"#{@module_name_filter.to_s.classify}::Filter".constantize;g'
  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{module_name.to_s.classify}")::Filter' "$directory" | xargs sed -i '' 's;Itil.const_get("#{module_name.to_s.classify}")::Filter;"#{module_name.to_s.classify}::Filter".constantize;g'
  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{@parent_class}::Filter::DEFAULT_SORT")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{@parent_class}::Filter::DEFAULT_SORT");"#{@parent_class}::Filter::DEFAULT_SORT".constantize;g'
  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{@parent_class}::Filter::DEFAULT_SORT_ORDER")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{@parent_class}::Filter::DEFAULT_SORT_ORDER");"#{@parent_class}::Filter::DEFAULT_SORT_ORDER".constantize;g'

  grep --include=\*.{rb,erb} -rlw '#{model_class_name}::Filter' "$directory" | xargs sed -i '' 's;#{model_class_name}::Filter;#{model_class_name.demodulize}::Filter;g'
done

#-----End-----Itil::(Problem|Change|Release)::Filter----------

#-----Start-----Itil::Api(Problem|Change|Release)Validation----------

mkdir -p components/problem/app/validations/problem
mv components/problem/app/validations/itil/api_problem_validation.rb components/problem/app/validations/problem/api_validation.rb

mkdir -p components/change/app/validations/change
mv components/change/app/validations/itil/api_change_validation.rb components/change/app/validations/change/api_validation.rb

mkdir -p components/release/app/validations/release
mv components/release/app/validations/itil/api_release_validation.rb components/release/app/validations/release/api_validation.rb

declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components" "db")

for directory in "${directories[@]}"; do
  echo "Replacing Itil::Api(Problem|Change|Release)Validation names in ${directory}"

  # Exact Match
  grep --include=\*.{rb,erb} -rlw "Itil::ApiProblemValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiProblemValidation[[:>:]];Problem::ApiValidation;g"
  grep --include=\*.{rb,erb} -rlw "Itil::ApiChangeValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiChangeValidation[[:>:]];Change::ApiValidation;g"
  grep --include=\*.{rb,erb} -rlw "Itil::ApiReleaseValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiReleaseValidation[[:>:]];Release::ApiValidation;g"

  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("Api#{@parent_class}Validation")' "$directory" | xargs sed -i '' 's;Itil.const_get("Api#{@parent_class}Validation");"#{@parent_class}::ApiValidation".constantize;g'

done

#-----End-----Itil::Api(Problem|Change|Release)Validation----------

#-----Start-----Itil::(Problem|Change|Release)Blueprint----------

mkdir -p components/problem/app/blueprints/problem
mv -v components/problem/app/blueprints/itil/problem_blueprint.rb components/problem/app/blueprints/problem

# Change blueprint dir already exist
mv -v components/change/app/blueprints/itil/change_blueprint.rb components/change/app/blueprints/change

# Release blueprint dir already exist
mv -v components/release/app/blueprints/itil/release_blueprint.rb components/release/app/blueprints/release

declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components")

for directory in "${directories[@]}"; do
  echo "Replacing Itil::(Problem|Change|Release)Blueprint names in ${directory}"

  # Exact Match
  grep --include=\*.{rb,erb} -rlw "Itil::ProblemBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProblemBlueprint[[:>:]];Problem::ProblemBlueprint;g"
  grep --include=\*.{rb,erb} -rlw "Itil::ChangeBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ChangeBlueprint[[:>:]];Change::ChangeBlueprint;g"
  grep --include=\*.{rb,erb} -rlw "Itil::ReleaseBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ReleaseBlueprint[[:>:]];Release::ReleaseBlueprint;g"

  grep --include=\*.{rb,erb} -rlw 'Itil.const_get("#{@parent_class}Blueprint")' "$directory" | xargs sed -i '' 's;Itil.const_get("#{@parent_class}Blueprint");"#{@parent_class}::#{@parent_class}Blueprint".constantize;g'

done

#-----End-----Itil::(Problem|Change|Release)Blueprint----------

#---------------------------------Git add----------------------------------------------------------------
git add components

#---------------------------------The End----------------------------------------------------------------
