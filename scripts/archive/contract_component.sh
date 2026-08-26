#!/bin/bash

#---------------------------------Start------------------------------------------------------------------
COMPONENT_NAME="contract"
readonly COMPONENT_NAME

NAMESPACE="cmdb"
readonly NAMESPACE

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create helpdesk component
rails g custom_engine $COMPONENT_NAME --namespace $NAMESPACE

declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components" "db")

#---------------------------------Gemspec------------------------------------------------------------------
# Entering in component directory
cd ${COMPONENT_PATH} || exit
# Update gemspec
sed -i '' 's/4.2.11.1/4.2.11.3/; s/AuthorName/Midhun Thimmapuram/; s/firstname.lastname/midhun.thimmapuram/' "${COMPONENT_NAME}.gemspec"
sed -i '' 's~https://github.com/freshdesk/itildesk/components/contract~https://github.com/freshdesk/itildesk/tree/prestaging/components/contract~g' "${COMPONENT_NAME}.gemspec"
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
declare -a contract_models=("contract" "contract_type_field_data" "contract_renewal" "contract_item"
                            "contract_renewal_item" "contract_type" "contract_type_field" "contract_type_field_choice")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${contract_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done

mkdir -p "${COMPONENT_MODELS_PATH}/contract_item"
mv -v lib/itil/custom_reports/common/contract_item_custom_reports.rb "${COMPONENT_MODELS_PATH}/contract_item"

mkdir -p "${COMPONENT_MODELS_PATH}/contract_renewal"
mv -v lib/itil/custom_reports/common/contract_renewal_custom_reports.rb "${COMPONENT_MODELS_PATH}/contract_renewal"

#---Move filter---
mkdir -p "${COMPONENT_MODELS_PATH}/filters"
mv -v "${APP_MODELS_PATH}/filters/custom_contract_filter.rb" "${COMPONENT_MODELS_PATH}/filters"

#--Move license---
mkdir -p "${COMPONENT_MODELS_PATH}/contract"
mv -v "${APP_MODELS_PATH}/contract/license.rb" "${COMPONENT_MODELS_PATH}/contract"

#---------------------------------V1 Controllers-----------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"
## Controllers
APP_CONTROLLERS_PATH="app/controllers/cmdb"
readonly APP_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/cmdb"
readonly COMPONENT_CONTROLLERS_PATH

mkdir -p "${COMPONENT_CONTROLLERS_PATH}"

mv -v "${APP_CONTROLLERS_PATH}/contracts_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
mv -v "${APP_CONTROLLERS_PATH}/contract_types_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
mv -v "${APP_CONTROLLERS_PATH}/contract_type_fields_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"

mv -v "app/controllers/contract_export_controller.rb" "${COMPONENT_PATH}/app/controllers"

#---------------------------------Views---------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"
# Move contract erb files
# Note: This could be done before replacing named path, but partials are rendered from main app controllers.

mkdir -p "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/contracts" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/contract_types" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/contract_type_fields" "${COMPONENT_PATH}/app/views/cmdb"

#---------------------------------Config------------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/files/contract/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------API-Controllers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API controllers"
COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/contract"
readonly COMPONENT_API_CONTROLLERS_PATH

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}"
declare -a api_controllers=("api_contracts" "api_contract_types" "api_contract_type_fields" "api_contract_renewals")
for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/cmdb/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
  sed -i '' 's/ApiApplicationController/Contract::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
  sed -i '' 's/class Cmdb/class Contract/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
done

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_contracts_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/contracts_controller.rb"
sed -i '' 's/class Contract::ApiContractsController/class Contract::ContractsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/contracts_controller.rb"

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_contract_types_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/contract_types_controller.rb"
sed -i '' 's/class Contract::ApiContractTypesController/class Contract::ContractTypesController/;' "${COMPONENT_API_CONTROLLERS_PATH}/contract_types_controller.rb"

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_contract_type_fields_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/contract_type_fields_controller.rb"
sed -i '' 's/class Contract::ApiContractTypeFieldsController/class Contract::ContractTypeFieldsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/contract_type_fields_controller.rb"

mv -v "${COMPONENT_API_CONTROLLERS_PATH}/api_contract_renewals_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/contract_renewals_controller.rb"
sed -i '' 's/class Contract::ApiContractRenewalsController/class Contract::ContractRenewalsController/;' "${COMPONENT_API_CONTROLLERS_PATH}/contract_renewals_controller.rb"

#----------------------application_controller--------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} application_controller"
#Move cmdb/contract/application_controller to contract/application_controller
mv -v "${COMPONENT_CONTROLLERS_PATH}/contract/application_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}"
#Set namespace as 'Contract' for 'ApplicationController'
sed -i '' 's/module Cmdb::Contract/module Contract/;' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

#---------------------------------Delegators------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} delegators files"

COMPONENT_DELEGATOR_PATH="${COMPONENT_PATH}/app/delegators/contract"
readonly COMPONENT_DELEGATOR_PATH
mkdir -p "${COMPONENT_DELEGATOR_PATH}"

mv -v "api/app/delegators/cmdb/contract_delegator.rb" "${COMPONENT_DELEGATOR_PATH}"
sed -i '' 's/class Cmdb::/class Contract::/;' "${COMPONENT_DELEGATOR_PATH}/contract_delegator.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ContractDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractDelegator[[:>:]];Contract::ContractDelegator;g"
done

#---------------------------------Helpers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} helper files"
COMPONENT_HELPER_PATH="${COMPONENT_PATH}/app/helpers/cmdb"
readonly COMPONENT_HELPER_PATH
mkdir -p "${COMPONENT_HELPER_PATH}"

mv -v "app/helpers/cmdb/contracts_helper.rb" "${COMPONENT_HELPER_PATH}"
mv -v "app/helpers/cmdb/contract_type_fields_helper.rb" "${COMPONENT_HELPER_PATH}"

#---------------------------------Validations-----------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} validation files"
mkdir -p "${COMPONENT_PATH}/app/validations/contract"

declare -a validations=("contract" "contract_renewal_item")
for validation in "${validations[@]}"; do
  mv -v "api/app/validations/cmdb/${validation}_validation.rb" "${COMPONENT_PATH}/app/validations/contract"
  sed -i '' 's/class Cmdb::/class Contract::/;' "${COMPONENT_PATH}/app/validations/contract/${validation}_validation.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ContractValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractValidation[[:>:]];Contract::ContractValidation;g"
  grep --include=\*.rb -rlw "Cmdb::ContractRenewalItemValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractRenewalItemValidation[[:>:]];Contract::ContractRenewalItemValidation;g"
done

#---------------------------------Blueprints------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"
COMPONENT_BLUEPRINT_PATH="${COMPONENT_PATH}/app/blueprints/contract"
readonly COMPONENT_BLUEPRINT_PATH
mkdir -p "${COMPONENT_BLUEPRINT_PATH}"

declare -a blueprints=("contract" "contract_renewal" "license" "contract_type" "contract_type_field")
for blueprint in "${blueprints[@]}"; do
  mv -v "app/blueprints/cmdb/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
  sed -i '' 's/class Cmdb::/class Contract::/;' "${COMPONENT_BLUEPRINT_PATH}/${blueprint}_blueprint.rb"
done

# Cmdb::ContractTypeFieldChoicesTransformer
mv -v "app/blueprints/cmdb/contract_type_field_choices_transformer.rb" "${COMPONENT_BLUEPRINT_PATH}"
sed -i '' 's/class Cmdb::/class Contract::/;' "${COMPONENT_BLUEPRINT_PATH}/contract_type_field_choices_transformer.rb"

for directory in "${directories[@]}"; do
  # Blueprints
  grep --include=\*.rb -rlw "Cmdb::ContractBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractBlueprint[[:>:]];Contract::ContractBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ContractRenewalBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractRenewalBlueprint[[:>:]];Contract::ContractRenewalBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::LicenseBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::LicenseBlueprint[[:>:]];Contract::LicenseBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ContractTypeBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractTypeBlueprint[[:>:]];Contract::ContractTypeBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ContractTypeFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractTypeFieldBlueprint[[:>:]];Contract::ContractTypeFieldBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ContractTypeFieldChoicesTransformer" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractTypeFieldChoicesTransformer[[:>:]];Contract::ContractTypeFieldChoicesTransformer;g"
done

#---------------------------------Drops------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} drop files"

mkdir -p "${COMPONENT_PATH}/app/drops/contract"

mv -v "app/drops/cmdb/contract_drop.rb" "${COMPONENT_PATH}/app/drops/contract"
sed -i '' 's/class Cmdb::/class Contract::/;' "${COMPONENT_PATH}/app/drops/contract/contract_drop.rb"

mv -v "app/drops/cmdb/contract_renewal_drop.rb" "${COMPONENT_PATH}/app/drops/contract"
sed -i '' 's/class Cmdb::/class Contract::/;' "${COMPONENT_PATH}/app/drops/contract/contract_renewal_drop.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ContractDrop" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractDrop[[:>:]];Contract::ContractDrop;g"
  grep --include=\*.rb -rlw "Cmdb::ContractRenewalDrop" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractRenewalDrop[[:>:]];Contract::ContractRenewalDrop;g"
done

#---------------------------------Workers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} Worker files"
COMPONENT_WORKER_PATH="${COMPONENT_PATH}/app/workers/contract"
readonly COMPONENT_WORKER_PATH
mkdir -p "${COMPONENT_WORKER_PATH}"

cp -v "app/workers/export/contract_exporter.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Export::ContractExporter/class Contract::ContractExporter/;' "${COMPONENT_WORKER_PATH}/contract_exporter.rb"
sed -i '' 's/Export::ContractExporter/Contract::ContractExporter/;' "app/workers/export/base.rb"

# new worker changes uncomment if going forward
#cp -v "app/workers/contract_status_updater.rb" "${COMPONENT_WORKER_PATH}"
#sed -i '' 's/class ContractStatusUpdater/class Contract::ContractStatusUpdater/;' "${COMPONENT_WORKER_PATH}/contract_status_updater.rb"
#
#cp -v "app/workers/contract_status_updater_tz.rb" "${COMPONENT_WORKER_PATH}"
#sed -i '' 's/class ContractStatusUpdaterTz/class Contract::ContractStatusUpdaterTz/;' "${COMPONENT_WORKER_PATH}/contract_status_updater_tz.rb"
#
#sed -i '' 's/ContractStatusUpdaterTz/Contract::ContractStatusUpdaterTz/;' "app/controllers/fdadmin/scheduled_jobs_controller.rb"
#sed -i '' 's/(ContractStatusUpdater/(Contract::ContractStatusUpdater/;' "${COMPONENT_WORKER_PATH}/contract_status_updater_tz.rb"
#sed -i '' 's/(ContractStatusUpdater/(Contract::ContractStatusUpdater/;' "test/api/functional/cmdb/applications_controller_test.rb"

#---------------------------------Library------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"

COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib/contract"
readonly COMPONENT_LIB_PATH

declare -a lib_modules=("contract_constants" "contract_helper_methods" "contract_service_helper")
for lib_module in "${lib_modules[@]}"; do
  mv -v "lib/cmdb/${lib_module}.rb" "${COMPONENT_LIB_PATH}"
  sed -i '' 's/module Cmdb::/module Contract::/;' "${COMPONENT_LIB_PATH}/${lib_module}.rb"
done

COMPONENT_LIB_CACHE_PATH="${COMPONENT_LIB_PATH}/cache"
readonly COMPONENT_LIB_CACHE_PATH
mkdir -p "${COMPONENT_LIB_CACHE_PATH}"
mv -v "lib/cache/memcache/cmdb/contract_type.rb" "${COMPONENT_LIB_CACHE_PATH}"
sed -i '' 's/module Cache::Memcache::Cmdb::ContractType/module Contract::Cache::ContractType/;' "${COMPONENT_LIB_CACHE_PATH}/contract_type.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.{rb,erb} -rlw "Cmdb::ContractConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractConstants[[:>:]];Contract::ContractConstants;g"
  grep --include=\*.rb -rlw "Cmdb::ContractHelperMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractHelperMethods[[:>:]];Contract::ContractHelperMethods;g"
  grep --include=\*.rb -rlw "Cmdb::ContractServiceHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractServiceHelper[[:>:]];Contract::ContractServiceHelper;g"
  grep --include=\*.rb -rlw "Cache::Memcache::Cmdb::ContractType" "$directory" | xargs sed -i '' "s;[[:<:]]Cache::Memcache::Cmdb::ContractType[[:>:]];Contract::Cache::ContractType;g"
done

#---------------------------------Services--------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} services files"
mkdir -p "${COMPONENT_PATH}/app/services/contract"

declare -a services=("contract_create_service" "contract_response" "contract_service" "contract_update_service")
for service in "${services[@]}"; do
  mv -v "app/services/cmdb/${service}.rb" "${COMPONENT_PATH}/app/services/contract"
  sed -i '' 's/class Cmdb::/class Contract::/;' "${COMPONENT_PATH}/app/services/contract/${service}.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ContractCreateService" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractCreateService[[:>:]];Contract::ContractCreateService;g"
  grep --include=\*.rb -rlw "Cmdb::ContractResponse" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractResponse[[:>:]];Contract::ContractResponse;g"
  grep --include=\*.rb -rlw "Cmdb::ContractService" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractService[[:>:]];Contract::ContractService;g"
  grep --include=\*.rb -rlw "Cmdb::ContractUpdateService" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractUpdateService[[:>:]];Contract::ContractUpdateService;g"
done

#---------------------------------Rspec-----------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"

#--controller--
COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/cmdb"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}"

mv -v "spec/controllers/cmdb/contracts_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_PATH}/contracts_controller_spec.rb"

mv -v "spec/controllers/cmdb/contracts_controller_api_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_PATH}/contracts_controller_api_spec.rb"

mv -v "spec/controllers/cmdb/contract_types_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_PATH}/contract_types_controller_spec.rb"

mv -v "spec/controllers/cmdb/contract_type_fields_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_PATH}/contract_type_fields_controller_spec.rb"

mv -v "spec/controllers/contract_export_controller_spec.rb" "${COMPONENT_PATH}/spec/controllers"
sed -i '' "s~require 'spec_helper'~require_relative '../spec_helper'~g" "${COMPONENT_PATH}/spec/controllers/contract_export_controller_spec.rb"

#---------------------------------Minitest---------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"

#--controller--
COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/contract"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"

mv -v "test/api/functional/cmdb/api_contracts_controller_test.rb" "${COMPONENT_TEST_PATH}/"
sed -i '' 's/ActionController::TestCase/Contract::TestCase/;' "${COMPONENT_TEST_PATH}/api_contracts_controller_test.rb"
mv -v "${COMPONENT_TEST_PATH}/api_contracts_controller_test.rb" "${COMPONENT_TEST_PATH}/contracts_controller_test.rb"
sed -i '' 's/module Cmdb/module Contract/;' "${COMPONENT_TEST_PATH}/contracts_controller_test.rb"
sed -i '' 's/class ApiContractsControllerTest/class ContractsControllerTest/;' "${COMPONENT_TEST_PATH}/contracts_controller_test.rb"
sed -i '' "s+require_relative '../../../core/helpers/controller_test_helper'+require_relative '../../../../../test/core/helpers/controller_test_helper'+;" "${COMPONENT_TEST_PATH}/contracts_controller_test.rb"

mv -v "test/api/functional/cmdb/api_contract_types_controller_test.rb" "${COMPONENT_TEST_PATH}/"
sed -i '' 's/ActionController::TestCase/Contract::TestCase/;' "${COMPONENT_TEST_PATH}/api_contract_types_controller_test.rb"
mv -v "${COMPONENT_TEST_PATH}/api_contract_types_controller_test.rb" "${COMPONENT_TEST_PATH}/contract_types_controller_test.rb"
sed -i '' 's/module Cmdb/module Contract/;' "${COMPONENT_TEST_PATH}/contract_types_controller_test.rb"
sed -i '' 's/class ApiContractTypesControllerTest/class ContractTypesControllerTest/;' "${COMPONENT_TEST_PATH}/contract_types_controller_test.rb"
sed -i '' "s+require_relative '../../../core/helpers/controller_test_helper'+require_relative '../../../../../test/core/helpers/controller_test_helper'+;" "${COMPONENT_TEST_PATH}/contract_types_controller_test.rb"

mv -v "test/api/functional/cmdb/api_contract_type_fields_controller_test.rb" "${COMPONENT_TEST_PATH}/"
sed -i '' 's/ActionController::TestCase/Contract::TestCase/;' "${COMPONENT_TEST_PATH}/api_contract_type_fields_controller_test.rb"
mv -v "${COMPONENT_TEST_PATH}/api_contract_type_fields_controller_test.rb" "${COMPONENT_TEST_PATH}/contract_type_fields_controller_test.rb"
sed -i '' 's/module Cmdb/module Contract/;' "${COMPONENT_TEST_PATH}/contract_type_fields_controller_test.rb"
sed -i '' 's/class ApiContractTypeFieldsControllerTest/class ContractTypeFieldsControllerTest/;' "${COMPONENT_TEST_PATH}/contract_type_fields_controller_test.rb"
sed -i '' "s+require_relative '../../../core/helpers/controller_test_helper'+require_relative '../../../../../test/core/helpers/controller_test_helper'+;" "${COMPONENT_TEST_PATH}/contract_type_fields_controller_test.rb"

mv -v "test/api/functional/cmdb/api_contract_renewals_controller_test.rb" "${COMPONENT_TEST_PATH}/"
sed -i '' 's/ActionController::TestCase/Contract::TestCase/;' "${COMPONENT_TEST_PATH}/api_contract_renewals_controller_test.rb"
mv -v "${COMPONENT_TEST_PATH}/api_contract_renewals_controller_test.rb" "${COMPONENT_TEST_PATH}/contract_renewals_controller_test.rb"
sed -i '' 's/module Cmdb/module Contract/;' "${COMPONENT_TEST_PATH}/contract_renewals_controller_test.rb"
sed -i '' 's/class ApiContractRenewalsControllerTest/class ContractRenewalsControllerTest/;' "${COMPONENT_TEST_PATH}/contract_renewals_controller_test.rb"
sed -i '' "s+require_relative '../../../core/helpers/controller_test_helper'+require_relative '../../../../../test/core/helpers/controller_test_helper'+;" "${COMPONENT_TEST_PATH}/contract_renewals_controller_test.rb"

#--helpers--
COMPONENT_TEST_HELPER_PATH="${COMPONENT_PATH}/test/helpers/contract"
readonly COMPONENT_TEST_HELPER_PATH
mkdir -p "${COMPONENT_TEST_HELPER_PATH}"

#--test_helper.rb--
sed -i '' 's/module Cmdb::Contract/module Contract/;' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4i\
Dir["#{Rails.root}/components/contract/test/helpers/**/*.rb"].each { |file| require file }' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4G' "${COMPONENT_PATH}/test/test_helper.rb"

sed -i '' '5i\
require "#{Rails.root}/components/software/spec/helpers/software/applications_test_helper.rb"' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '5G' "${COMPONENT_PATH}/test/test_helper.rb"

declare -a test_helpers=("contracts" "api_contracts" "api_contract_types" "api_contract_type_fields")
for file in "${test_helpers[@]}"; do
  mv -v "test/api/helpers/cmdb/${file}_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
  sed -i '' 's/module Cmdb::/module Contract::/;' "${COMPONENT_TEST_HELPER_PATH}/${file}_test_helper.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ContractsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ContractsTestHelper[[:>:]];Contract::ContractsTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::ApiContractsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApiContractsTestHelper[[:>:]];Contract::ApiContractsTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::ApiContractTypesTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApiContractTypesTestHelper[[:>:]];Contract::ApiContractTypesTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::ApiContractTypeFieldsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ApiContractTypeFieldsTestHelper[[:>:]];Contract::ApiContractTypeFieldsTestHelper;g"
done

#sed -i '' 's/include Contract::ContractsTestHelper/include ::Contract::ContractsTestHelper/;' "test/api/functional/cmdb/api_contract_type_fields_controller_test.rb"
#sed -i '' 's/Contract::ContractConstants/::Contract::ContractConstants/g;' "test/api/functional/cmdb/api_contract_type_fields_controller_test.rb"

#---------------------------------Migrations------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} migration files"
APP_MIGRATE_PATH="db/migrate"

COMPONENT_MIGRATE_PATH="${COMPONENT_PATH}/db/migrate"
mkdir -p "${COMPONENT_MIGRATE_PATH}"

declare -a contract_migrations=(
"20141113105757_create_cmdb_contracts.rb"
"20141204145203_create_cmdb_contract_items.rb"
"20150106074713_add_default_contract.rb"
"20150225105507_create_cmdb_contract_type_field_data.rb"
"20150705152739_create_cmdb_contract_renewals.rb"
"20150706064916_migrate_contract_data_to_renewals.rb"
"20151017094759_remove_duplicated_contract_columns.rb"
"20160404065247_add_delegatee_id_to_contract_renewals.rb"
"20161108134824_add_license_key_column_to_contract_renewals.rb"
"20180307102742_add_application_id_to_cmdb_contracts.rb"
"20181003132449_add_index_on_account_id_display_id_to_cmdb_contract.rb"
"20190924052839_add_group_to_contracts.rb"
"20200213135230_add_subscription_columns_to_contracts.rb"
"20200220073921_cmdb_contract_renewal_items.rb"
"20200228105524_copy_count_and_cost_to_renewal_items.rb"
"20160314123405_add_approver_mandatory_to_cmdb_contract_types.rb"
"20150220070201_create_cmdb_contract_types.rb"
"20151030125754_populate_default_contract_types.rb"
"20181231065521_add_allow_edit_contract_to_cmdb_contract_type.rb"
"20190610115855_resequence_impacted_contract_type_fields.rb"
"20150223130230_create_cmdb_contract_type_fields.rb"
"20150225105718_create_cmdb_contract_type_field_choices.rb"
)

for migration in "${contract_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}" "${COMPONENT_MIGRATE_PATH}"
done

#---------------------------------Fixtures------------------------------------------------------------------
APP_FIXTURES_PATH="db/itil/fixtures"

COMPONENT_FIXTURES_PATH="${COMPONENT_PATH}/db/fixtures"
mkdir -p "${COMPONENT_FIXTURES_PATH}"

cp -v "${APP_FIXTURES_PATH}/914_cmdb_contract_types.rb" "${COMPONENT_FIXTURES_PATH}"
cp -v "${APP_FIXTURES_PATH}/915_cmdb_contract.rb" "${COMPONENT_FIXTURES_PATH}"

#---------------------------------Contract component over------------------------------------------------------------------
#---------------------------------Git add----------------------------------------------------------------
git add components
