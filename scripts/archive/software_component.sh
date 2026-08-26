#!/bin/bash

#---------------------------------Start------------------------------------------------------------------
COMPONENT_NAME="software"
readonly COMPONENT_NAME

NAMESPACE="cmdb"
readonly NAMESPACE

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create software component
rails g custom_engine $COMPONENT_NAME --namespace $NAMESPACE

# adding db directory for Cmdb::SamHelper
declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components" "db")
#---------------------------------Gemspec------------------------------------------------------------------
# Entering in component directory
cd ${COMPONENT_PATH} || exit
# Update gemspec
sed -i '' 's/4.2.11.1/4.2.11.3/; s/AuthorName/Surabhi Ojha/; s/firstname.lastname/surabhi.ojha/' "${COMPONENT_NAME}.gemspec"
sed -i '' 's~https://github.com/freshdesk/itildesk/components/software~https://github.com/freshdesk/itildesk/tree/prestaging/components/software~g' "${COMPONENT_NAME}.gemspec"
# Delete isolate_namespace
sed -i '' '/isolate_namespace/d' "lib/${COMPONENT_NAME}/engine.rb"

# Exiting from component directory to repo root
cd ../..
#---------------------------------Models------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Model Files"
APP_MODELS_PATH="app/models/cmdb"
readonly APP_MODELS_PATH
COMPONENT_MODELS_PATH="${COMPONENT_PATH}/app/models/cmdb"
readonly COMPONENT_MODELS_PATH
mkdir -p "${COMPONENT_MODELS_PATH}"

# Declare model files to be moved from $APP_MODELS_PATH
declare -a software_models=("application" "application_field_data" "application_text_field_data" "application_source"
                            "application_installation" "application_user" "application_user_additional_data" "application_user_source"
                            "application_insight" "application_request" "application_category" "source_mapping"
                            "application_form" "application_form_field" "application_form_field_choice" "blacklisted_software")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${software_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done

COMPONENT_MODELS_INSTALLATION_PATH="${COMPONENT_MODELS_PATH}/application_installation"
mkdir -p "${COMPONENT_MODELS_INSTALLATION_PATH}"
mv -v "app/models/cmdb/application_installation/central_v2_methods.rb" "${COMPONENT_MODELS_INSTALLATION_PATH}"

mkdir -p "${COMPONENT_PATH}/app/models/directory"
mv -v "app/models/directory/software.rb" "${COMPONENT_PATH}/app/models/directory"

#---filters---
APP_FILTERS_MODELS_PATH="app/models/cmdb/filters"
readonly APP_FILTERS_MODELS_PATH
COMPONENT_MODELS_FILTERS_PATH="${COMPONENT_PATH}/app/models/cmdb/filters"
readonly COMPONENT_MODELS_FILTERS_PATH
mkdir -p "${COMPONENT_MODELS_FILTERS_PATH}"
declare -a software_filters=("application_filter" "application_user_filter")
for model in "${software_filters[@]}"; do
  mv -v "${APP_FILTERS_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_FILTERS_PATH}"
done

#--concerns---
APP_CONCERNS_MODELS_PATH="app/models/concerns/cmdb"
readonly APP_CONCERNS_MODELS_PATH
COMPONENT_MODELS_CONCERNS_PATH="${COMPONENT_PATH}/app/models/concerns/software"
readonly COMPONENT_MODELS_CONCERNS_PATH
mkdir -p "${COMPONENT_MODELS_CONCERNS_PATH}"

declare -a software_concerns=("application_filter_concern" "application_insight_concern" "application_search"
                              "application_user_filter_concern" "require_feature_checks_concern" "saas_action_concern")

for concern in "${software_concerns[@]}"; do
  mv -v "${APP_CONCERNS_MODELS_PATH}/${concern}.rb" "${COMPONENT_MODELS_CONCERNS_PATH}"
  sed -i '' 's/module Concerns::Cmdb::/module Software::/;' "${COMPONENT_MODELS_CONCERNS_PATH}/${concern}.rb"
done

# Concerns::Directory::SoftwareSearch
mv -v "app/models/concerns/directory/software_search.rb" "${COMPONENT_MODELS_CONCERNS_PATH}"
sed -i '' 's/Concerns::Directory::SoftwareSearch/Software::SoftwareSearch/;' "${COMPONENT_MODELS_CONCERNS_PATH}/software_search.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Concerns::Cmdb::ApplicationFilterConcern" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Cmdb::ApplicationFilterConcern[[:>:]];Software::ApplicationFilterConcern;g"
  grep --include=\*.rb -rlw "Concerns::Cmdb::ApplicationInsightConcern" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Cmdb::ApplicationInsightConcern[[:>:]];Software::ApplicationInsightConcern;g"
  grep --include=\*.rb -rlw "Concerns::Cmdb::ApplicationSearch" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Cmdb::ApplicationSearch[[:>:]];Software::ApplicationSearch;g"
  grep --include=\*.rb -rlw "Concerns::Cmdb::ApplicationUserFilterConcern" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Cmdb::ApplicationUserFilterConcern[[:>:]];Software::ApplicationUserFilterConcern;g"
  grep --include=\*.rb -rlw "Concerns::Cmdb::RequireFeatureChecksConcern" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Cmdb::RequireFeatureChecksConcern[[:>:]];Software::RequireFeatureChecksConcern;g"
  grep --include=\*.rb -rlw "Concerns::Cmdb::SaasActionConcern" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Cmdb::SaasActionConcern[[:>:]];Software::SaasActionConcern;g"
  grep --include=\*.rb -rlw "Concerns::Directory::SoftwareSearch" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Directory::SoftwareSearch[[:>:]];Software::SoftwareSearch;g"
done

#---------------------------------Views------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"
# v1
mkdir -p "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/applications" "${COMPONENT_PATH}/app/views/cmdb"
# v2
mkdir -p "${COMPONENT_PATH}/app/views/software"
mv -v "api/app/views/cmdb/application_categories" "${COMPONENT_PATH}/app/views/software"
mv -v "api/app/views/cmdb/application_installations" "${COMPONENT_PATH}/app/views/software"

#---------------------------------Controllers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API V2 controllers"
COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/software"
readonly COMPONENT_API_CONTROLLERS_PATH

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}"
declare -a api_controllers=("applications" "application_users" "application_spends" "application_installations"
                            "application_insights" "application_categories" "saas_actions" "application_fields")
declare -a api_controllers_class_name=()
for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/cmdb/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
  sed -i '' 's/ApiApplicationController/Software::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
  sed -i '' 's/class Cmdb/class Software/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
done

sed -i '' 's/< Cmdb::ApplicationUsersController/< Software::ApplicationUsersController/;' "api/app/controllers/channel/cmdb/application_users_controller.rb"
sed -i '' 's/< Cmdb::ApplicationsController/< Software::ApplicationsController/;' "api/app/controllers/channel/cmdb/applications_controller.rb"

# Directory::SoftwaresController
mv -v "api/app/controllers/directory/softwares_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
sed -i '' 's/ApiApplicationController/Software::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/softwares_controller.rb"
sed -i '' 's/class Directory/class Software/;' "${COMPONENT_API_CONTROLLERS_PATH}/softwares_controller.rb"

# SaasManagementController
mv -v "api/app/controllers/saas_management_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
sed -i '' 's/ApiApplicationController/Software::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/saas_management_controller.rb"
sed -i '' 's/class SaasManagementController/class Software::SaasManagementController/;' "${COMPONENT_API_CONTROLLERS_PATH}/saas_management_controller.rb"

# Channel::Cmdb::ApplicationsController -> Software::Channel::ApplicationUsersController
# Channel::Cmdb::ApplicationUsersController -> Software::Channel::ApplicationUsersController

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}/channel"
declare -a api_channel_controllers=("applications" "application_users")
for file in "${api_channel_controllers[@]}"; do
  mv -v "api/app/controllers/channel/cmdb/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/channel"
  sed -i '' 's/class Channel::Cmdb/class Software::Channel/;' "${COMPONENT_API_CONTROLLERS_PATH}/channel/${file}_controller.rb"
done

echo "Processing ${COMPONENT_NAME} V1 controllers"
mv -v "app/controllers/software_export_controller.rb" "${COMPONENT_PATH}/app/controllers/"

#----------------------application_controller--------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} application_controller"
# Move cmdb/software/application_controller to software/application_controller
mv -v "${COMPONENT_PATH}/app/controllers/cmdb/software/application_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}"
sed -i '' 's/module Cmdb::Software/module Software/;' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

#---------------------------------Config------------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/files/software/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------Blueprints------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"

COMPONENT_BLUEPRINT_PATH="${COMPONENT_PATH}/app/blueprints/software"
readonly COMPONENT_BLUEPRINT_PATH
mkdir -p "${COMPONENT_BLUEPRINT_PATH}"

declare -a blueprints=("application" "application_category" "application_insight"
                      "application_installation" "application_spend" "application_user" "manufacturer")
for blueprint in "${blueprints[@]}"; do
  mv -v "app/blueprints/cmdb/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
  sed -i '' 's/class Cmdb::/class Software::/;' "${COMPONENT_BLUEPRINT_PATH}/${blueprint}_blueprint.rb"
done
# Directory::SoftwareBlueprint
mv -v "app/blueprints/directory/software_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
sed -i '' 's/class Directory::/class Software::/;' "${COMPONENT_BLUEPRINT_PATH}/software_blueprint.rb"

# Itil::FormFieldBlueprint
mv -v "app/blueprints/itil/form_field_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
sed -i '' 's/class Itil::/class Software::/;' "${COMPONENT_BLUEPRINT_PATH}/form_field_blueprint.rb"

for directory in "${directories[@]}"; do
  # Blueprints
  grep --include=\*.rb -rlw "Directory::SoftwareBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Directory::SoftwareBlueprint[[:>:]];Software::SoftwareBlueprint;g"
  grep --include=\*.rb -rlw "Itil::FormFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::FormFieldBlueprint[[:>:]];Software::FormFieldBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationBlueprint[[:>:]];Software::ApplicationBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationCategoryBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationCategoryBlueprint[[:>:]];Software::ApplicationCategoryBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationInsightBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationInsightBlueprint[[:>:]];Software::ApplicationInsightBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationInstallationBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationInstallationBlueprint[[:>:]];Software::ApplicationInstallationBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationSpendBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationSpendBlueprint[[:>:]];Software::ApplicationSpendBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationUserBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationUserBlueprint[[:>:]];Software::ApplicationUserBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ManufacturerBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ManufacturerBlueprint[[:>:]];Software::ManufacturerBlueprint;g"
done

#---------------------------------Constants------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} constants files"

COMPONENT_CONSTANTS_PATH="${COMPONENT_PATH}/app/constants/software"
readonly COMPONENT_CONSTANTS_PATH
mkdir -p "${COMPONENT_CONSTANTS_PATH}"

declare -a constants=("application" "app_category" "application_insight"
                      "app_installation" "application_spend" "application_user" "saas_action")
for constant in "${constants[@]}"; do
  mv -v "api/app/constants/cmdb/${constant}_constants.rb" "${COMPONENT_CONSTANTS_PATH}"
  sed -i '' 's/module Cmdb::/module Software::/;' "${COMPONENT_CONSTANTS_PATH}/${constant}_constants.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ApplicationConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationConstants[[:>:]];Software::ApplicationConstants;g"
  grep --include=\*.rb -rlw "Cmdb::AppInstallationConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AppInstallationConstants[[:>:]];Software::AppInstallationConstants;g"
  grep --include=\*.rb -rlw "Cmdb::AppCategoryConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AppCategoryConstants[[:>:]];Software::AppCategoryConstants;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationInsightConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationInsightConstants[[:>:]];Software::ApplicationInsightConstants;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationSpendConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationSpendConstants[[:>:]];Software::ApplicationSpendConstants;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationUserConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationUserConstants[[:>:]];Software::ApplicationUserConstants;g"
  grep --include=\*.rb -rlw "Cmdb::SaasActionConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SaasActionConstants[[:>:]];Software::SaasActionConstants;g"
done

#---------------------------------Validations------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} validation files"

COMPONENT_VALIDATION_PATH="${COMPONENT_PATH}/app/validations/software"
readonly COMPONENT_VALIDATION_PATH
mkdir -p "${COMPONENT_VALIDATION_PATH}"

declare -a validations=("app_category_filter" "application_insight_filter" "application_filter"
                      "app_installation_filter" "application_spend_filter" "application_user_filter"
                      "application_usage" "application_user_usage" "saas_action" "saas_action_field")
for validation in "${validations[@]}"; do
  mv -v "api/app/validations/cmdb/${validation}_validation.rb" "${COMPONENT_VALIDATION_PATH}"
  sed -i '' 's/class Cmdb::/class Software::/;' "${COMPONENT_VALIDATION_PATH}/${validation}_validation.rb"
done
# Directory::SoftwareFilterValidation
mv -v "api/app/validations/directory/software_filter_validation.rb" "${COMPONENT_VALIDATION_PATH}"
sed -i '' 's/class Directory::/class Software::/;' "${COMPONENT_VALIDATION_PATH}/software_filter_validation.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::AppCategoryFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AppCategoryFilterValidation[[:>:]];Software::AppCategoryFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::AppInstallationFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AppInstallationFilterValidation[[:>:]];Software::AppInstallationFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationFilterValidation[[:>:]];Software::ApplicationFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationInsightFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationInsightFilterValidation[[:>:]];Software::ApplicationInsightFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationSpendFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationSpendFilterValidation[[:>:]];Software::ApplicationSpendFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationUsageValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationUsageValidation[[:>:]];Software::ApplicationUsageValidation;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationUserFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationUserFilterValidation[[:>:]];Software::ApplicationUserFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationUserUsageValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationUserUsageValidation[[:>:]];Software::ApplicationUserUsageValidation;g"
  grep --include=\*.rb -rlw "Cmdb::SaasActionValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SaasActionValidation[[:>:]];Software::SaasActionValidation;g"
  grep --include=\*.rb -rlw "Cmdb::SaasActionFieldValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SaasActionFieldValidation[[:>:]];Software::SaasActionFieldValidation;g"
  grep --include=\*.rb -rlw "Directory::SoftwareFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Directory::SoftwareFilterValidation[[:>:]];Software::SoftwareFilterValidation;g"
done

#---------------------------------Decorators------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} decorators files"

COMPONENT_DECORATOR_PATH="${COMPONENT_PATH}/app/decorators/software"
readonly COMPONENT_DECORATOR_PATH
mkdir -p "${COMPONENT_DECORATOR_PATH}"

declare -a decorators=("application_category" "application_installation")
for decorator in "${decorators[@]}"; do
  mv -v "api/app/decorators/cmdb/${decorator}_decorator.rb" "${COMPONENT_DECORATOR_PATH}"
  sed -i '' 's/module Cmdb/module Software/;' "${COMPONENT_DECORATOR_PATH}/${decorator}_decorator.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ApplicationCategoryDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationCategoryDecorator[[:>:]];Software::ApplicationCategoryDecorator;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationInstallationDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationInstallationDecorator[[:>:]];Software::ApplicationInstallationDecorator;g"
done

#---------------------------------Delegators------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} delegators files"

COMPONENT_DELEGATOR_PATH="${COMPONENT_PATH}/app/delegators/software"
readonly COMPONENT_DELEGATOR_PATH
mkdir -p "${COMPONENT_DELEGATOR_PATH}"

declare -a delegators=("application" "application_installation" "application_user")
for delegator in "${delegators[@]}"; do
  mv -v "api/app/delegators/cmdb/${delegator}_delegator.rb" "${COMPONENT_DELEGATOR_PATH}"
  sed -i '' 's/class Cmdb::/class Software::/;' "${COMPONENT_DELEGATOR_PATH}/${delegator}_delegator.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ApplicationDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationDelegator[[:>:]];Software::ApplicationDelegator;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationInstallationDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationInstallationDelegator[[:>:]];Software::ApplicationInstallationDelegator;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationUserDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationUserDelegator[[:>:]];Software::ApplicationUserDelegator;g"
done

#---------------------------------Workers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} Worker files"
COMPONENT_WORKER_PATH="${COMPONENT_PATH}/app/workers/software"
readonly COMPONENT_WORKER_PATH
mkdir -p "${COMPONENT_WORKER_PATH}"

cp -v "app/workers/destroy_cmdb_applications.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class DestroyCmdbApplications/class Software::DestroyCmdbApplications/;' "${COMPONENT_WORKER_PATH}/destroy_cmdb_applications.rb"

cp -v "app/workers/discovered_applications_to_review.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class DiscoveredApplicationsToReview/class Software::DiscoveredApplicationsToReview/;' "${COMPONENT_WORKER_PATH}/discovered_applications_to_review.rb"

cp -v "app/workers/saas_action_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class SaasActionWorker/class Software::SaasActionWorker/;' "${COMPONENT_WORKER_PATH}/saas_action_worker.rb"

cp -v "app/workers/export/software_exporter.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Export::SoftwareExporter/class Software::SoftwareExporter/;' "${COMPONENT_WORKER_PATH}/software_exporter.rb"

cp -v "app/workers/clear_saas_addon_trial.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class ClearSaasAddonTrial/class Software::ClearSaasAddonTrial/;' "${COMPONENT_WORKER_PATH}/clear_saas_addon_trial.rb"

cp -v "app/workers/initiate_saas_pollers.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class InitiateSaasPollers/class Software::InitiateSaasPollers/;' "${COMPONENT_WORKER_PATH}/initiate_saas_pollers.rb"

cp -v "app/workers/saas_app_data_processor.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class SaasAppDataProcessor/class Software::SaasAppDataProcessor/;' "${COMPONENT_WORKER_PATH}/saas_app_data_processor.rb"

cp -v "app/workers/saas_app_user_data_processor.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class SaasAppUserDataProcessor/class Software::SaasAppUserDataProcessor/;' "${COMPONENT_WORKER_PATH}/saas_app_user_data_processor.rb"

cp -v "app/workers/saas_data_poller.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class SaasDataPoller/class Software::SaasDataPoller/;' "${COMPONENT_WORKER_PATH}/saas_data_poller.rb"

# cannot do global find and replace because of no namespace.
sed -i '' 's/DestroyCmdbApplications/Software::DestroyCmdbApplications/;' "${COMPONENT_API_CONTROLLERS_PATH}/applications_controller.rb"
sed -i '' 's/DiscoveredApplicationsToReview/Software::DiscoveredApplicationsToReview/;' "${COMPONENT_API_CONTROLLERS_PATH}/applications_controller.rb"
sed -i '' 's/SaasActionWorker/Software::SaasActionWorker/;' "${COMPONENT_API_CONTROLLERS_PATH}/saas_actions_controller.rb"
sed -i '' 's/SaasActionWorker/Software::SaasActionWorker/;' "test/api/functional/cmdb/saas_actions_controller_test.rb"
sed -i '' 's/Export::SoftwareExporter/Software::SoftwareExporter/;' "app/workers/export/base.rb"
sed -i '' 's/ClearSaasAddonTrial/Software::ClearSaasAddonTrial/;' "app/controllers/fdadmin/scheduled_jobs_controller.rb"
sed -i '' 's/InitiateSaasPollers/Software::InitiateSaasPollers/;' "app/controllers/fdadmin/scheduled_jobs_controller.rb"
sed -i '' 's/SaasDataPoller/Software::SaasDataPoller/;' "${COMPONENT_WORKER_PATH}/initiate_saas_pollers.rb"
sed -i '' 's/SaasAppDataProcessor/Software::SaasAppDataProcessor/;' "${COMPONENT_WORKER_PATH}/saas_data_poller.rb"
sed -i '' 's/SaasAppUserDataProcessor/Software::SaasAppUserDataProcessor/;' "${COMPONENT_WORKER_PATH}/saas_data_poller.rb"

#---------------------------------Library------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"

COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib/software"
readonly COMPONENT_LIB_PATH

mv -v "api/lib/cmdb_application_helper.rb" "${COMPONENT_LIB_PATH}"
# this is not needed else the for loop makes it module Software::Software::CmdbApplicationHelper
# sed -i '' 's/module CmdbApplicationHelper/module Software::CmdbApplicationHelper/;' "${COMPONENT_LIB_PATH}/cmdb_application_helper.rb"

mv -v "lib/cmdb/sam_helper.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module Cmdb::SamHelper/module Software::SamHelper/;' "${COMPONENT_LIB_PATH}/sam_helper.rb"

mv -v "lib/cmdb/software_export_utils.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module Cmdb::SoftwareExportUtils/module Software::SoftwareExportUtils/;' "${COMPONENT_LIB_PATH}/software_export_utils.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "CmdbApplicationHelper" "$directory" | xargs sed -i '' "s;[[:<:]]CmdbApplicationHelper[[:>:]];Software::CmdbApplicationHelper;g"
  grep --include=\*.rb -rlw "Cmdb::SamHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SamHelper[[:>:]];Software::SamHelper;g"
  grep --include=\*.rb -rlw "Cmdb::SoftwareExportUtils" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SoftwareExportUtils[[:>:]];Software::SoftwareExportUtils;g"
done

#--worker concerns
declare -a worker_concerns=("saas_app_processor" "saas_app_user_processor" "saas_poller" "saas_processor_util" "error")
for worker_concern in "${worker_concerns[@]}"; do
  mv -v "app/workers/concerns/${worker_concern}.rb" "${COMPONENT_LIB_PATH}"
  sed -i '' 's/module Concerns::/module Software::/;' "${COMPONENT_LIB_PATH}/${worker_concern}.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Concerns::SaasAppProcessor" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::SaasAppProcessor[[:>:]];Software::SaasAppProcessor;g"
  grep --include=\*.rb -rlw "Concerns::SaasAppUserProcessor" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::SaasAppUserProcessor[[:>:]];Software::SaasAppUserProcessor;g"
  grep --include=\*.rb -rlw "Concerns::SaasPoller" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::SaasPoller[[:>:]];Software::SaasPoller;g"
  grep --include=\*.rb -rlw "Concerns::SaasProcessorUtil" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::SaasProcessorUtil[[:>:]];Software::SaasProcessorUtil;g"
  grep --include=\*.rb -rlw "Concerns::Error" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Error[[:>:]];Software::Error;g"
done

#---------------------------------Rspec------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"

COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}"

mv -v "spec/controllers/software_export_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../spec_helper'~g" "${COMPONENT_SPEC_PATH}/software_export_controller_spec.rb"

#---------------------------------Minitest------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"

#--controller--
COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/software"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"

declare -a test_controllers=("applications" "application_users" "application_spends" "application_installations"
                              "application_insights" "application_categories" "saas_actions" "application_fields")
for file in "${test_controllers[@]}"; do
  mv -v "test/api/functional/cmdb/${file}_controller_test.rb" "${COMPONENT_TEST_PATH}/"
  sed -i '' 's/ActionController::TestCase/Software::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
  sed -i '' 's/module Cmdb/module Software/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
done

sed -i '' 's/class Cmdb::/class Software::/;' "${COMPONENT_TEST_PATH}/application_fields_controller_test.rb"

mv -v "test/api/functional/directory/softwares_controller_test.rb" "${COMPONENT_TEST_PATH}/"
sed -i '' 's/ActionController::TestCase/Software::TestCase/;' "${COMPONENT_TEST_PATH}/softwares_controller_test.rb"
sed -i '' 's/module Directory/module Software/;' "${COMPONENT_TEST_PATH}/softwares_controller_test.rb"

mv -v "test/api/functional/saas_management_controller_test.rb" "${COMPONENT_TEST_PATH}/"
sed -i '' 's/ActionController::TestCase/Software::TestCase/;' "${COMPONENT_TEST_PATH}/saas_management_controller_test.rb"
sed -i '' 's/class SaasManagementControllerTest/class Software::SaasManagementControllerTest/;' "${COMPONENT_TEST_PATH}/saas_management_controller_test.rb"
sed -i '' "s~require_relative '../test_helper'~require_relative '../../test_helper'~g" "${COMPONENT_TEST_PATH}/saas_management_controller_test.rb"

mkdir -p "${COMPONENT_TEST_PATH}/channel"
mv -v "test/api/functional/channel/cmdb/applications_controller_test.rb" "${COMPONENT_TEST_PATH}/channel"
sed -i '' 's/ActionController::TestCase/Software::TestCase/;' "${COMPONENT_TEST_PATH}/channel/applications_controller_test.rb"
sed -i '' 's/Channel::Cmdb::ApplicationsControllerTest/Software::Channel::ApplicationsControllerTest/;' "${COMPONENT_TEST_PATH}/channel/applications_controller_test.rb"

mv -v "test/api/functional/channel/cmdb/application_users_controller_test.rb" "${COMPONENT_TEST_PATH}/channel"
sed -i '' 's/ActionController::TestCase/Software::TestCase/;' "${COMPONENT_TEST_PATH}/channel/application_users_controller_test.rb"
sed -i '' 's/Channel::Cmdb::ApplicationUsersControllerTest/Software::Channel::ApplicationUsersControllerTest/;' "${COMPONENT_TEST_PATH}/channel/application_users_controller_test.rb"

#--helpers--
COMPONENT_TEST_HELPER_PATH="${COMPONENT_PATH}/test/helpers/software"
readonly COMPONENT_TEST_HELPER_PATH
mkdir -p "${COMPONENT_TEST_HELPER_PATH}"

#--test_helper.rb--
sed -i '' 's/module Cmdb::Software/module Software/;' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4i\
Dir["#{Rails.root}/components/software/test/helpers/**/*.rb"].each { |file| require file }' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4G' "${COMPONENT_PATH}/test/test_helper.rb"

sed -i '' '5i\
require "#{Rails.root}/components/contract/test/helpers/contract/contracts_test_helper.rb"' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '5G' "${COMPONENT_PATH}/test/test_helper.rb"

declare -a test_helpers=("applications" "application_installations" "application_users" "application_spends"
                        "application_insights" "saas_actions")
for file in "${test_helpers[@]}"; do
  mv -v "test/api/helpers/cmdb/${file}_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
  sed -i '' 's/module Cmdb::/module Software::/;' "${COMPONENT_TEST_HELPER_PATH}/${file}_test_helper.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::SaasActionsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SaasActionsTestHelper[[:>:]];Software::SaasActionsTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationsTestHelper[[:>:]];Software::ApplicationsTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationUsersTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationUsersTestHelper[[:>:]];Software::ApplicationUsersTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationSpendsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationSpendsTestHelper[[:>:]];Software::ApplicationSpendsTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationInstallationsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationInstallationsTestHelper[[:>:]];Software::ApplicationInstallationsTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::ApplicationInsightsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApplicationInsightsTestHelper[[:>:]];Software::ApplicationInsightsTestHelper;g"
done

#---------------------------------Migrations------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} migration files"
APP_MIGRATE_PATH="db/migrate"

SOFTWARE_MIGRATE_PATH="${COMPONENT_PATH}/db/migrate"
mkdir -p "${SOFTWARE_MIGRATE_PATH}"

declare -a software_migrations=(
"20171128100012_create_cmdb_applications.rb"
"20180522201233_partition_sam_tables.rb"
"20190903054338_add_columns_to_cmdb_applications.rb"
"20191022102600_add_deleted_to_cmdb_applications.rb"
"20200406073429_add_directory_ref_id_and_created_by_columns_to_cmdb_applications.rb"
"20200426152211_add_instance_identifier_to_cmdb_applications.rb"
"20200720065126_remove_installation_count_column_from_cmdb_applications.rb"
"20200729061657_cmdb_usage_data.rb"
"20201019041310_add_usage_columns_to_cmdb_applications.rb"
"20201215070749_add_alias_name_to_cmdb_applications.rb"
"20201221133733_set_alias_name_to_cmdb_applications.rb"
"20210201003006_add_author_type_column_to_cmdb_applications.rb"
"20210201005505_update_default_value_for_few_columns_in_cmdb_applications.rb"
"20210201041334_alter_default_value_for_few_columns_in_cmdb_applications.rb"
"20210623072104_add_last_installations_discovery_date_column_to_cmdb_applications.rb"
"20200527070927_cmdb_application_field_data.rb"
"20200527070941_cmdb_application_text_field_data.rb"
"20171128100419_create_cmdb_application_installations.rb"
"20180529135238_add_source_column_to_cmdb_application_installations.rb"
"20210419050212_add_columns_for_usage_data_in_cmdb_application_installations.rb"
"20190913055724_create_cmdb_application_users.rb"
"20200806080021_create_cmdb_application_user_additional_data.rb"
"20200903124912_create_cmdb_application_insights.rb"
"20171128100439_create_cmdb_application_categories.rb"
"20190903060953_create_cmdb_source_mappings.rb"
"20200527094759_create_cmdb_application_form.rb"
"20140307102507_create_cmdb_blacklisted_software.rb"
"20140308074142_add_blacklisted_software_for_accounts.rb"
)
for migration in "${software_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}" "${SOFTWARE_MIGRATE_PATH}"
done

#---------------------------------Software component over------------------------------------------------------------------
#---------------------------------Git add----------------------------------------------------------------
git add components
