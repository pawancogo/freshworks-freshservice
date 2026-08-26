#!/bin/bash

#---------------------------------Start------------------------------------------------------------------
COMPONENT_NAME="cmdb"
readonly COMPONENT_NAME

COMPONENT_PATH="components/${COMPONENT_NAME}"
readonly COMPONENT_PATH

# Delete everything from component_path from previous run
rm -rf $COMPONENT_PATH
# Create cmdb component
rails g custom_engine $COMPONENT_NAME

declare -a directories=("config" "security" "api" "app" "lib" "spec" "test" "components" "db")

#---------------------------------Gemspec------------------------------------------------------------------
# Entering in component directory
cd ${COMPONENT_PATH} || exit
# Update gemspec
sed -i '' 's/4.2.11.1/4.2.11.3/; s/AuthorName/Surabhi Ojha/; s/firstname.lastname/surabhi.ojha/' "${COMPONENT_NAME}.gemspec"
sed -i '' 's~https://github.com/freshdesk/itildesk/components/cmdb~https://github.com/freshdesk/itildesk/tree/prestaging/components/cmdb~g' "${COMPONENT_NAME}.gemspec"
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
declare -a cmdb_models=("expense" "request" "relationship_type" "location" "ad_user_field_mapping")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${cmdb_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done


mkdir -p "${COMPONENT_MODELS_PATH}/finance"
mv -v "app/models/cmdb/finance/depreciation.rb" "${COMPONENT_MODELS_PATH}/finance"

# Models with Itil namespace:
APP_MODELS_ITIL_PATH="app/models/itil"
readonly APP_MODELS_ITIL_PATH
COMPONENT_MODELS_ITIL_PATH="${COMPONENT_PATH}/app/models/itil"
readonly COMPONENT_MODELS_ITIL_PATH
mkdir -p "${COMPONENT_MODELS_ITIL_PATH}"

# Declare model files to be moved from $APP_MODELS_ITIL_PATH
declare -a itil_models=("product" "product_type" "product_vendor" "vendor" "vendor_form" "vendor_form_field" "vendor_form_field_choice"
                          "vendor_field_data" "vendor_text_field_data" "scan_agent" "probe" "scan_agent_session" "probe_session")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${itil_models[@]}"; do
  mv -v "${APP_MODELS_ITIL_PATH}/${model}.rb" "${COMPONENT_MODELS_ITIL_PATH}"
done

mv -v "${APP_MODELS_ITIL_PATH}/vendor" "${COMPONENT_MODELS_ITIL_PATH}"

#---------------------------------V1 Controllers----------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"
## Controllers

# Controllers with Itil namespace:
APP_CONTROLLERS_ITIL_PATH="app/controllers/itil"
readonly APP_CONTROLLERS_ITIL_PATH
COMPONENT_CONTROLLERS_ITIL_PATH="${COMPONENT_PATH}/app/controllers/itil"
readonly COMPONENT_CONTROLLERS_ITIL_PATH

mkdir -p "${COMPONENT_CONTROLLERS_ITIL_PATH}"

# Declare controllers files to be moved from $APP_CONTROLLERS_ITIL_PATH
declare -a itil_controllers=("products" "products_export" "products_import" "vendors" "vendors_export" "vendors_import" "probes"
                              "probe_settings" "probes_ui" "discoveries" "scan_agents" "scan_agents_ui")

# Move files from $APP_CONTROLLERS_ITIL_PATH to $COMPONENT_CONTROLLERS_ITIL_PATH
for controller in "${itil_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_ITIL_PATH}/${controller}_controller.rb" "${COMPONENT_CONTROLLERS_ITIL_PATH}"
done

APP_CONTROLLERS_PATH="app/controllers/cmdb"
readonly APP_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/cmdb"
readonly COMPONENT_CONTROLLERS_PATH

# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
declare -a  cmdb_controllers=("ad_user_field_mappings" "relationship_types" "locations" "locations_import" "finance")

# Move files from $APP_CONTROLLERS_PATH to $COMPONENT_CONTROLLERS_PATH
for controller in "${cmdb_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}/${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
done

mv -v "${APP_CONTROLLERS_PATH}/finance" "${COMPONENT_CONTROLLERS_PATH}"
#---------------------------------Views--------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"

# Move itil erb files
# Note: This could be done before replacing named path, but partials are rendered from main app controllers.
mkdir -p "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/products" "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/products_import" "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/vendors" "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/vendors_import" "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/probe_settings" "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/probes_ui" "${COMPONENT_PATH}/app/views/itil"
mv -v "app/views/itil/scan_agents_ui" "${COMPONENT_PATH}/app/views/itil"

# cmdb namespace controller view
mkdir -p "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/ad_user_field_mappings" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/locations" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/locations_import" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/relationship_types" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/finance" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/probe_mailer" "${COMPONENT_PATH}/app/views/cmdb/probe_mailer"


# API Views
mv -v "api/app/views/itil/api_products" "${COMPONENT_PATH}/app/views/cmdb"

# API view references
for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "itil/api_products/show" "$directory" | xargs sed -i '' "s;[[:<:]]itil/api_products/show[[:>:]];cmdb/api_products/show;g"
done

#---------------------------------Config------------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/files/cmdb/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------API-Controllers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API controllers"
COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/cmdb"
readonly COMPONENT_API_CONTROLLERS_PATH

declare -a api_itil_controllers=("vendor_fields" "api_products" "api_product_vendors" "api_vendors")
for file in "${api_itil_controllers[@]}"; do
  mv -v "api/app/controllers/itil/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
  sed -i '' 's/ApiApplicationController/Cmdb::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
  sed -i '' 's/class Itil/class Cmdb/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
done

declare -a api_controllers=("api_relationship_types" "api_locations")
for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/cmdb/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
  sed -i '' 's/ApiApplicationController/Cmdb::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
done

#----------------------application_controller--------------------------------------------------------------

sed -i '' '/[[:<:]]ApiApplicationController[[:>:]]/ a\
  \    include Cmdb::Engine.routes.url_helpers
  ' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

#---------------------------------Blueprints------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"
COMPONENT_BLUEPRINT_PATH="${COMPONENT_PATH}/app/blueprints/cmdb"
readonly COMPONENT_BLUEPRINT_PATH
mkdir -p "${COMPONENT_BLUEPRINT_PATH}"

declare -a itil_blueprints=("product" "vendor" "vendor_field")

for blueprint in "${itil_blueprints[@]}"; do
  mv -v "app/blueprints/itil/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
  sed -i '' 's/class Itil::/class Cmdb::/;' "${COMPONENT_BLUEPRINT_PATH}/${blueprint}_blueprint.rb"
done

declare -a cmdb_blueprints=("relationship_type" "location")

for blueprint in "${cmdb_blueprints[@]}"; do
  mv -v "app/blueprints/cmdb/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
done

for directory in "${directories[@]}"; do
  # Blueprints
  grep --include=\*.rb -rlw "Itil::ProductBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProductBlueprint[[:>:]];Cmdb::ProductBlueprint;g"
  grep --include=\*.rb -rlw "Itil::VendorBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::VendorBlueprint[[:>:]];Cmdb::VendorBlueprint;g"
  grep --include=\*.rb -rlw "Itil::VendorFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::VendorFieldBlueprint[[:>:]];Cmdb::VendorFieldBlueprint;g"
done

#---------------------------------Constants-------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} constants files"

COMPONENT_CONSTANTS_PATH="${COMPONENT_PATH}/app/constants/cmdb"
readonly COMPONENT_CONSTANTS_PATH
mkdir -p "${COMPONENT_CONSTANTS_PATH}"

declare -a itil_constants=("product" "vendor")
for constant in "${itil_constants[@]}"; do
  mv -v "api/app/constants/itil/${constant}_constants.rb" "${COMPONENT_CONSTANTS_PATH}"
  sed -i '' 's/module Itil::/module Cmdb::/;' "${COMPONENT_CONSTANTS_PATH}/${constant}_constants.rb"
done

declare -a cmdb_constants=("location")
for constant in "${cmdb_constants[@]}"; do
  mv -v "api/app/constants/cmdb/${constant}_constants.rb" "${COMPONENT_CONSTANTS_PATH}"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Itil::ProductConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProductConstants[[:>:]];Cmdb::ProductConstants;g"
  grep --include=\*.rb -rlw "Itil::VendorConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::VendorConstants[[:>:]];Cmdb::VendorConstants;g"
done

#---------------------------------Decorators------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} decorator files"
mkdir -p "${COMPONENT_PATH}/app/decorators/cmdb"

mv -v "api/app/decorators/itil/product_decorator.rb" "${COMPONENT_PATH}/app/decorators/cmdb"
sed -i '' 's/module Itil/module Cmdb/;' "${COMPONENT_PATH}/app/decorators/cmdb/product_decorator.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Itil::ProductDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProductDecorator[[:>:]];Cmdb::ProductDecorator;g"
done

#---------------------------------Delegators------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} delegators files"

COMPONENT_DELEGATOR_PATH="${COMPONENT_PATH}/app/delegators/cmdb"
readonly COMPONENT_DELEGATOR_PATH
mkdir -p "${COMPONENT_DELEGATOR_PATH}"

mv -v "api/app/delegators/itil/product_delegator.rb" "${COMPONENT_DELEGATOR_PATH}"
sed -i '' 's/class Itil::/class Cmdb::/;' "${COMPONENT_DELEGATOR_PATH}/product_delegator.rb"

mv -v "api/app/delegators/cmdb/location_delegator.rb" "${COMPONENT_DELEGATOR_PATH}"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Itil::ProductDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProductDelegator[[:>:]];Cmdb::ProductDelegator;g"
done

#---------------------------------Validations-----------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} validation files"
mkdir -p "${COMPONENT_PATH}/app/validations/cmdb"

declare -a itil_validations=("product_filter" "vendor_filter")
for validation in "${itil_validations[@]}"; do
  mv -v "api/app/validations/itil/${validation}_validation.rb" "${COMPONENT_PATH}/app/validations/cmdb"
  sed -i '' 's/class Itil::/class Cmdb::/;' "${COMPONENT_PATH}/app/validations/cmdb/${validation}_validation.rb"
done

mv -v "api/app/validations/cmdb/location_filter_validation.rb" "${COMPONENT_PATH}/app/validations/cmdb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Itil::ProductFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProductFilterValidation[[:>:]];Cmdb::ProductFilterValidation;g"
  grep --include=\*.rb -rlw "Itil::VendorFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::VendorFilterValidation[[:>:]];Cmdb::VendorFilterValidation;g"
done

#---------------------------------Helpers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} helper files"
COMPONENT_HELPER_PATH="${COMPONENT_PATH}/app/helpers/cmdb"
readonly COMPONENT_HELPER_PATH
mkdir -p "${COMPONENT_HELPER_PATH}"

declare -a helpers=("ad_user_field_mappings" "import" "locations" "locations_import")
for helper in "${helpers[@]}"; do
  mv -v "app/helpers/cmdb/${helper}_helper.rb" "${COMPONENT_HELPER_PATH}"
done

COMPONENT_ITIL_HELPER_PATH="${COMPONENT_PATH}/app/helpers/itil"
readonly COMPONENT_ITIL_HELPER_PATH
mkdir -p "${COMPONENT_ITIL_HELPER_PATH}"

declare -a itil_helpers=("probes_ui" "products" "products_import" "scan_agents_ui" "vendors" "vendors_import")
for helper in "${itil_helpers[@]}"; do
  mv -v "app/helpers/itil/${helper}_helper.rb" "${COMPONENT_ITIL_HELPER_PATH}"
done

#---------------------------------Mailers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} mailer files"
mkdir -p "${COMPONENT_PATH}/app/mailers/cmdb"
mv -v "app/mailers/cmdb/probe_mailer.rb" "${COMPONENT_PATH}/app/mailers/cmdb"

#---------------------------------Services--------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} services files"
mkdir -p "${COMPONENT_PATH}/app/services/cmdb"
mv -v "app/services/cmdb/discovery" "${COMPONENT_PATH}/app/services/cmdb"

#---------------------------------Validators V1-----------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} Validators V1 files"
mkdir -p "${COMPONENT_PATH}/app/validators/cmdb"

declare -a validators=("location_import")
for validator in "${validators[@]}"; do
  mv -v "app/validators/cmdb/${validator}_validation.rb" "${COMPONENT_PATH}/app/validators/cmdb"
done

#---------------------------------Validators V2-----------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} Validators V2 files"
mkdir -p "${COMPONENT_PATH}/app/validators/cmdb"

declare -a api_validators=("relationship_associated_node" "relationship_type" "self_relationship")
for validator in "${api_validators[@]}"; do
  mv -v "api/app/validators/cmdb/${validator}_validator.rb" "${COMPONENT_PATH}/app/validators/cmdb"
done

#---------------------------------Workers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} Worker files"
COMPONENT_WORKER_PATH="${COMPONENT_PATH}/app/workers/cmdb"
readonly COMPONENT_WORKER_PATH
mkdir -p "${COMPONENT_WORKER_PATH}"

cp -v "app/workers/discovery_downloads_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class DiscoveryDownloadsWorker/class Cmdb::DiscoveryDownloadsWorker/;' "${COMPONENT_WORKER_PATH}/discovery_downloads_worker.rb"

cp -v "app/workers/scan_agent_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/ScanAgentWorker/Cmdb::ScanAgentWorker/;' "${COMPONENT_WORKER_PATH}/scan_agent_worker.rb"

cp -v "app/workers/software_usage_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class SoftwareUsageWorker/class Cmdb::SoftwareUsageWorker/;' "${COMPONENT_WORKER_PATH}/software_usage_worker.rb"

cp -v "app/workers/import/itil_products_import.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Import::ItilProductsImport/class Cmdb::ItilProductsImport/;' "${COMPONENT_WORKER_PATH}/itil_products_import.rb"

cp -v "app/workers/import/itil_products_import_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Import::ItilProductsImportWorker/class Cmdb::ItilProductsImportWorker/;' "${COMPONENT_WORKER_PATH}/itil_products_import_worker.rb"

cp -v "app/workers/import/itil_vendors_import.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Import::ItilVendorsImport/class Cmdb::ItilVendorsImport/;' "${COMPONENT_WORKER_PATH}/itil_vendors_import.rb"

cp -v "app/workers/import/itil_vendors_import_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Import::ItilVendorsImportWorker/class Cmdb::ItilVendorsImportWorker/;' "${COMPONENT_WORKER_PATH}/itil_vendors_import_worker.rb"

cp -v "app/workers/import/locations.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Import::Locations/class Cmdb::Locations/;' "${COMPONENT_WORKER_PATH}/locations.rb"

cp -v "app/workers/export/products_exporter.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Export::ProductsExporter/class Cmdb::ProductsExporter/;' "${COMPONENT_WORKER_PATH}/products_exporter.rb"

cp -v "app/workers/export/vendors_exporter.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Export::VendorsExporter/class Cmdb::VendorsExporter/;' "${COMPONENT_WORKER_PATH}/vendors_exporter.rb"

cp -v "app/workers/probe_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class ProbeWorker/class Cmdb::ProbeWorker/;' "${COMPONENT_WORKER_PATH}/probe_worker.rb"

cp -v "app/workers/ad_users_import_status_notification.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class AdUsersImportStatusNotification/class Cmdb::AdUsersImportStatusNotification/;' "${COMPONENT_WORKER_PATH}/ad_users_import_status_notification.rb"

cp -v "lib/workers/update_product_assets.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/Workers::UpdateProductAssets/Cmdb::UpdateProductAssets/;' "${COMPONENT_WORKER_PATH}/update_product_assets.rb"

# global name change
sed -i '' 's/DiscoveryDownloadsWorker/Cmdb::DiscoveryDownloadsWorker/;' "components/cmdb/app/controllers/itil/probes_ui_controller.rb"
sed -i '' 's/DiscoveryDownloadsWorker/Cmdb::DiscoveryDownloadsWorker/;' "components/cmdb/app/controllers/itil/scan_agents_ui_controller.rb"
sed -i '' 's/ScanAgentWorker/Cmdb::ScanAgentWorker/;' "components/cmdb/app/controllers/itil/scan_agents_controller.rb"
sed -i '' 's/SoftwareUsageWorker/Cmdb::SoftwareUsageWorker/;' "components/cmdb/app/controllers/itil/scan_agents_controller.rb"
sed -i '' 's/Import::ItilProductsImport/Cmdb::ItilProductsImport/;' "components/cmdb/app/controllers/itil/products_import_controller.rb"
sed -i '' 's/Import::ItilProductsImportWorker/Cmdb::ItilProductsImportWorker/;' "${COMPONENT_WORKER_PATH}/itil_products_import.rb"
sed -i '' 's/Import::ItilVendorsImport/Cmdb::ItilVendorsImport/;' "components/cmdb/app/controllers/itil/vendors_import_controller.rb"
sed -i '' 's/Import::ItilVendorsImportWorker/Cmdb::ItilVendorsImportWorker/;' "${COMPONENT_WORKER_PATH}/itil_vendors_import.rb"
sed -i '' 's/Import::Locations/Cmdb::Locations/;' "components/cmdb/app/controllers/cmdb/locations_import_controller.rb"
sed -i '' 's/Export::ProductsExporter/Cmdb::ProductsExporter/;' "app/workers/export/base.rb"
sed -i '' 's/Export::VendorsExporter/Cmdb::VendorsExporter/;' "app/workers/export/base.rb"
sed -i '' 's/ProbeWorker/Cmdb::ProbeWorker/;' "components/cmdb/app/controllers/itil/probes_controller.rb"
sed -i '' 's/AdUsersImportStatusNotification/Cmdb::AdUsersImportStatusNotification/;' "components/cmdb/app/controllers/itil/probes_controller.rb"
sed -i '' 's/Workers::UpdateProductAssets/Cmdb::UpdateProductAssets/;' "components/cmdb/app/controllers/itil/products_controller.rb"

#---------------------------------Library------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"

COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib/cmdb"
readonly COMPONENT_LIB_PATH

declare -a cmdb_lib_files=("asset_scope" "application_classification" "application_installation_destroy_helper" "cmdb_helper"
                            "constants" "depreciation_calculator" "locations_import_constant" "software_helper_methods" "software_usage_service")
for lib_file in "${cmdb_lib_files[@]}"; do
  mv -v "lib/cmdb/${lib_file}.rb" "${COMPONENT_LIB_PATH}"
done

declare -a itil_lib_class=("vendors_import" "products_import")
for lib_file in "${itil_lib_class[@]}"; do
  mv -v "lib/itil/${lib_file}.rb" "${COMPONENT_LIB_PATH}"
  sed -i '' 's/class Itil::/class Cmdb::/;' "${COMPONENT_LIB_PATH}/${lib_file}.rb"
done

mv -v "api/lib/api_cmdb_helper.rb" "${COMPONENT_LIB_PATH}"

mkdir -p "${COMPONENT_LIB_PATH}/client"
declare -a itil_client_lib_class=("aws_discovery" "cloud_virtual_asset_discovery" "create_user" "discovery_handler" "hardware_ci_service" "status_delivery")
for lib_file in "${itil_client_lib_class[@]}"; do
  mv -v "lib/itil/client/${lib_file}.rb" "${COMPONENT_LIB_PATH}/client"
  sed -i '' 's/class Itil::/class Cmdb::/;' "${COMPONENT_LIB_PATH}/client/${lib_file}.rb"
done
declare -a itil_client_lib_module=("constants" "discovery_errors" "serial_number_handler")
for lib_file in "${itil_client_lib_module[@]}"; do
  mv -v "lib/itil/client/${lib_file}.rb" "${COMPONENT_LIB_PATH}/client"
  sed -i '' 's/module Itil/module Cmdb/;' "${COMPONENT_LIB_PATH}/client/${lib_file}.rb"
done

mv -v "lib/probe_details.rb" "${COMPONENT_LIB_PATH}"
#taken care in global replace
#sed -i '' 's/module ProbeDetails/module Cmdb::ProbeDetails/;' "${COMPONENT_LIB_PATH}/probe_details.rb"

mv -v "lib/cmdb_constants.rb" "${COMPONENT_LIB_PATH}"
#taken care in global replace
#sed -i '' 's/module CmdbConstants/module Cmdb::CmdbConstants/;' "${COMPONENT_LIB_PATH}/cmdb_constants.rb"

mv -v "lib/itil/scan_agents_util.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module Itil::/module Cmdb::/;' "${COMPONENT_LIB_PATH}/scan_agents_util.rb"

mkdir -p "${COMPONENT_LIB_PATH}/probe"
mv -v "lib/itil/probe/util.rb" "${COMPONENT_LIB_PATH}/probe"
sed -i '' 's/module Itil::/module Cmdb::/;' "${COMPONENT_LIB_PATH}/probe/util.rb"

mv -v "lib/cmdb/discovery" "${COMPONENT_LIB_PATH}" # lib/cmdb/discovery/constants.rb, lib/cmdb/discovery/tools_deployment.rb

for directory in "${directories[@]}"; do
  grep --include=\*.{rb,erb} -rlw "Itil::VendorsImport" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::VendorsImport[[:>:]];Cmdb::VendorsImport;g"
  grep --include=\*.{rb,erb} -rlw "Itil::ProductsImport" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProductsImport[[:>:]];Cmdb::ProductsImport;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Client::CloudVirtualAssetDiscovery" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Client::CloudVirtualAssetDiscovery[[:>:]];Cmdb::Client::CloudVirtualAssetDiscovery;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Client::CreateUser" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Client::CreateUser[[:>:]];Cmdb::Client::CreateUser;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Client::DiscoveryHandler" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Client::DiscoveryHandler[[:>:]];Cmdb::Client::DiscoveryHandler;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Client::HardwareCiService" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Client::HardwareCiService[[:>:]];Cmdb::Client::HardwareCiService;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Client::StatusDelivery" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Client::StatusDelivery[[:>:]];Cmdb::Client::StatusDelivery;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Client::Constants" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Client::Constants[[:>:]];Cmdb::Client::Constants;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Client::DiscoveryErrors" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Client::DiscoveryErrors[[:>:]];Cmdb::Client::DiscoveryErrors;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Client::SerialNumberHandler" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Client::SerialNumberHandler[[:>:]];Cmdb::Client::SerialNumberHandler;g"
  grep --include=\*.{rb,erb} -rlw "Itil::ScanAgentsUtil" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ScanAgentsUtil[[:>:]];Cmdb::ScanAgentsUtil;g"
  grep --include=\*.{rb,erb} -rlw "Itil::Probe::Util" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Probe::Util[[:>:]];Cmdb::Probe::Util;g"
  grep --include=\*.{rb,erb} -rlw "ProbeDetails" "$directory" | xargs sed -i '' "s;[[:<:]]ProbeDetails[[:>:]];Cmdb::ProbeDetails;g"
  grep --include=\*.{rb,erb} -rlw "CmdbConstants" "$directory" | xargs sed -i '' "s;[[:<:]]CmdbConstants[[:>:]];Cmdb::CmdbConstants;g"
  grep --include=\*.{rb,erb} -rlw "ApiCmdbHelper" "$directory" | xargs sed -i '' "s;[[:<:]]ApiCmdbHelper[[:>:]];Cmdb::ApiCmdbHelper;g"
  grep --include=\*.{rb,erb} -rlw "Itil::CustomReports::Constants::Cmdb::CmdbConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::CustomReports::Constants::Cmdb::CmdbConstants[[:>:]];Itil::CustomReports::Constants::CmdbConstants;g"
done

#---------------------------------Rspec-----------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"

#--itil controller--
COMPONENT_ITIL_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/itil"
readonly COMPONENT_ITIL_SPEC_PATH
mkdir -p "${COMPONENT_ITIL_SPEC_PATH}"

declare -a itil_controllers_spec=("products" "products_export" "products_import" "vendors" "probes"
                              "probe_settings" "probes_ui" "scan_agents" "scan_agents_ui")

# Move files from app spec to component spec
for controller in "${itil_controllers_spec[@]}"; do
  mv -v "spec/controllers/itil/${controller}_controller_spec.rb" "${COMPONENT_ITIL_SPEC_PATH}"
  sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_ITIL_SPEC_PATH}/${controller}_controller_spec.rb"
done

#--cmdb controller--
COMPONENT_CMDB_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/cmdb"
readonly COMPONENT_CMDB_SPEC_PATH
mkdir -p "${COMPONENT_CMDB_SPEC_PATH}"

declare -a cmdb_controllers_spec=("ad_user_field_mappings" "relationship_types" "locations" "locations_import"
                                  "finance")

# Move files from app spec to component spec
for controller in "${cmdb_controllers_spec[@]}"; do
  mv -v "spec/controllers/cmdb/${controller}_controller_spec.rb" "${COMPONENT_CMDB_SPEC_PATH}"
  sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_CMDB_SPEC_PATH}/${controller}_controller_spec.rb"
done

mv -v "spec/controllers/cmdb/finance" "${COMPONENT_CMDB_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../../spec_helper'~g" "${COMPONENT_CMDB_SPEC_PATH}/finance/depreciations_controller_spec.rb"

# library spec
COMPONENT_CMDB_LIB_SPEC_PATH="${COMPONENT_PATH}/spec/lib/cmdb"
readonly COMPONENT_CMDB_LIB_SPEC_PATH
mkdir -p "${COMPONENT_CMDB_LIB_SPEC_PATH}"

mv -v "spec/lib/cmdb/application_installation_destroy_helper_spec.rb" "${COMPONENT_CMDB_LIB_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_CMDB_LIB_SPEC_PATH}/application_installation_destroy_helper_spec.rb"

# helpers
COMPONENT_CMDB_SPEC_HELPER_PATH="${COMPONENT_PATH}/spec/helpers/cmdb"
mv -v "spec/support/ad_user_field_mappings_helper.rb" "${COMPONENT_CMDB_SPEC_HELPER_PATH}"
sed -i '' 's/module AdUserFieldMappingsHelper/module Cmdb::AdUserFieldMappingsHelper/;' "${COMPONENT_CMDB_SPEC_HELPER_PATH}/ad_user_field_mappings_helper.rb"
sed -i '' 's/include AdUserFieldMappingsHelper/include Cmdb::AdUserFieldMappingsHelper/;' "${COMPONENT_CMDB_SPEC_PATH}/ad_user_field_mappings_controller_spec.rb"

declare -a rspec_helpers=("discovery" "ad_user" "cmdb" "SAM" "product" "software_usage" "vendor")

# Move files from app spec to component spec
for helper in "${rspec_helpers[@]}"; do
  mv -v "spec/support/itil/${helper}_helper.rb" "${COMPONENT_CMDB_SPEC_HELPER_PATH}"
  sed -i '' 's/module Itil/module Cmdb/;' "${COMPONENT_CMDB_SPEC_HELPER_PATH}/${helper}_helper.rb"
done

mv -v "${COMPONENT_CMDB_SPEC_HELPER_PATH}/cmdb_helper.rb" "${COMPONENT_CMDB_SPEC_HELPER_PATH}/cmdb_test_helper.rb"
sed -i '' 's/module Cmdb::CmdbHelper/module Cmdb::CmdbTestHelper/;' "${COMPONENT_CMDB_SPEC_HELPER_PATH}/cmdb_test_helper.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Itil::DiscoveryHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::DiscoveryHelper[[:>:]];Cmdb::DiscoveryHelper;g"
  grep --include=\*.rb -rlw "Itil::AdUserHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::AdUserHelper[[:>:]];Cmdb::AdUserHelper;g"
  grep --include=\*.rb -rlw "Itil::CmdbHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::CmdbHelper[[:>:]];Cmdb::CmdbTestHelper;g"
  grep --include=\*.rb -rlw "Itil::SAMHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::SAMHelper[[:>:]];Cmdb::SAMHelper;g"
  grep --include=\*.rb -rlw "Itil::ProductHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ProductHelper[[:>:]];Cmdb::ProductHelper;g"
  grep --include=\*.rb -rlw "Itil::SoftwareUsageHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::SoftwareUsageHelper[[:>:]];Cmdb::SoftwareUsageHelper;g"
  grep --include=\*.rb -rlw "Itil::VendorHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::VendorHelper[[:>:]];Cmdb::VendorHelper;g"
done

#--spec_helper.rb--
sed -i '' '4i\
Dir["#{Rails.root}/components/cmdb/spec/helpers/**/*.rb"].each { |file| require file }' "${COMPONENT_PATH}/spec/spec_helper.rb"
sed -i '' '4G' "${COMPONENT_PATH}/spec/spec_helper.rb"

#---------------------------------Minitest---------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"

#--controller--
COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/cmdb"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"

declare -a itil_test_controllers=("vendor_fields" "api_products" "api_product_vendors" "api_vendors")
for file in "${itil_test_controllers[@]}"; do
  mv -v "test/api/functional/itil/${file}_controller_test.rb" "${COMPONENT_TEST_PATH}/"
  sed -i '' 's/ActionController::TestCase/Cmdb::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
  sed -i '' 's/module Itil/module Cmdb/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
done

declare -a api_test_controllers=("api_relationship_types" "api_locations")
for file in "${api_test_controllers[@]}"; do
  mv -v "test/api/functional/cmdb/${file}_controller_test.rb" "${COMPONENT_TEST_PATH}/"
  sed -i '' 's/ActionController::TestCase/Cmdb::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
done

#--helpers--
COMPONENT_TEST_HELPER_PATH="${COMPONENT_PATH}/test/helpers/cmdb"
readonly COMPONENT_TEST_HELPER_PATH
mkdir -p "${COMPONENT_TEST_HELPER_PATH}"

#--test_helper.rb--
sed -i '' '4i\
Dir["#{Rails.root}/components/cmdb/test/helpers/**/*.rb"].each { |file| require file }' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4G' "${COMPONENT_PATH}/test/test_helper.rb"

declare -a itil_test_helpers=("api_products" "api_vendors" "vendor_fields")
for file in "${itil_test_helpers[@]}"; do
  mv -v "test/api/helpers/itil/${file}_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
  sed -i '' 's/module Itil::/module Cmdb::/;' "${COMPONENT_TEST_HELPER_PATH}/${file}_test_helper.rb"
done

declare -a cmdb_test_helpers=("api_locations" "relationship_types")
for file in "${cmdb_test_helpers[@]}"; do
  mv -v "test/api/helpers/cmdb/${file}_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Itil::ApiProductsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiProductsTestHelper[[:>:]];Cmdb::ApiProductsTestHelper;g"
  grep --include=\*.rb -rlw "Itil::ApiVendorsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::ApiVendorsTestHelper[[:>:]];Cmdb::ApiVendorsTestHelper;g"
  grep --include=\*.rb -rlw "Itil::VendorFieldsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::VendorFieldsTestHelper[[:>:]];Cmdb::VendorFieldsTestHelper;g"
done

#---------------------------------Migrations------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} migration files"
APP_MIGRATE_PATH="db/migrate"

CMDB_MIGRATE_PATH="${COMPONENT_PATH}/db/migrate"
mkdir -p "${CMDB_MIGRATE_PATH}"

declare -a cmdb_migrations=(
"20130828054130_create_cmdb_requests.rb"
"20161228104208_add_from_to_cmdb_request.rb"
"20191125110903_add_item_type_column_to_cmdb_requests.rb"
"20140602143201_create_cmdb_expenses.rb"
"20140603122236_add_expenses_to_config_items.rb"
"20191113065620_add_columns_in_cmdb_expense.rb"
"20191118100841_drop_config_item_id_from_cmdb_expense.rb"
"20131230131554_change_column_product_type_to_ci_type.rb"
"20130723094945_create_itil_products.rb"
"20180529101622_convert_contract_product_as_application.rb"
"20180531202742_convert_software_ci_to_applications.rb"
"20131031101322_change_ci_to_big_int.rb"
"20130723103011_create_itil_product_types.rb"
"20131106123628_add_unique_index_for_product_type.rb"
"20130723095010_create_itil_product_vendors.rb"
"20131031102539_change_product_vendor_price_to_decimal.rb"
"20131004072146_add_quantity_to_itil_product_vendors.rb"
"20201104135225_add_primary_contact_columns_to_itil_vendors.rb"
"20171128100726_add_vendor_type_to_vendors.rb"
"20130723095041_create_itil_vendors.rb"
"20201123073821_populate_vendors_contact_fields.rb"
"20201210144420_change_vendor_contact_columns_size.rb"
"20131106124442_add_product_vendor_default_warranty.rb"
"20191111010225_add_unique_index_vendor_forms.rb"
"20190908100101_create_vendor_forms.rb"
"20190908100501_create_vendor_field_data.rb"
"20190908101010_create_vendor_text_field_data.rb"
"20131029132927_rename_itil_to_cmdb_relationship_types.rb"
"20130723061857_create_itil_relationship_types.rb"
"20141027095028_drop_cmdb_parent_location_column.rb"
"20140226054735_create_cmdb_locations.rb"
"20140314112341_add_default_locations.rb"
"20201118143748_move_contact_properties_to_location.rb"
"20201109071958_add_contact_columns_to_cmdb_locations.rb"
"20201210131107_change_cmdb_location_columns_length.rb"
"20140602142949_create_cmdb_finance_depreciations.rb"
"20140606100140_add_default_depreciations.rb"
"20170110061214_update_es_for_scan_agents.rb"
"20140901054258_create_scan_agent.rb"
"20150817073017_add_columns_to_itil_scan_agents.rb"
"20160510074609_add_user_field_map_to_probe.rb"
"20160510073400_create_ad_user_field_mappings.rb"
"20160510112803_populate_default_ad_user_field_mappings.rb"
"20140829051305_add_memcachekeys_for_probe.rb"
"20150421050817_migrate_probe_access_token_to_redis.rb"
"20130905063019_create_itil_probes.rb"
"20140722055615_add_location_id_to_itil_probes.rb"
"20140901112737_add_columns_to_itil_probes.rb"
"20141230125715_add_type_to_itil_probes.rb"
"20150602140135_add_attached_to_contains_realtionship.rb"
"20200521005435_change_forward_backward_rel_types_to_upstream_downstream.rb"
)
for migration in "${cmdb_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}" "${CMDB_MIGRATE_PATH}"
done

#---------------------------------Fixtures----------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} Fixtures files"

APP_FIXTURES_PATH="db/itil/fixtures"
CMDB_FIXTURES_PATH="components/cmdb/db/fixtures"
mkdir -p "${CMDB_FIXTURES_PATH}"

declare -a cmdb_fixtures=("809_vendor_form" "810_itil_vendors" "865_itil_products" "870_product_vendors" "881_cmdb_locations"
                          "895_cmdb_finance_depreciations" "917_sam" "940_ad_user_field_mappings")
for fixture in "${cmdb_fixtures[@]}"; do
  cp -v "${APP_FIXTURES_PATH}/${fixture}.rb" "${CMDB_FIXTURES_PATH}"
done

#---------------------------------Cmdb component over------------------------------------------------------------------
#---------------------------------Git add----------------------------------------------------------------
git add components
