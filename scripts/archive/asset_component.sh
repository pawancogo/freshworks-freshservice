#!/bin/bash

#---------------------------------Start------------------------------------------------------------------
COMPONENT_NAME="asset"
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
sed -i '' 's~https://github.com/freshdesk/itildesk/components/asset~https://github.com/freshdesk/itildesk/tree/prestaging/components/asset~g' "${COMPONENT_NAME}.gemspec"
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
declare -a asset_models=("config_item" "ci_relationship" "component" "ci_level_0_field"
                         "ci_level_1_field" "ci_level_2_field" "ci_level_3_field" "ci_level_4_field"
                         "software" "virtual_machine" "ci_type" "ci_type_field" "ci_type_field_values"
                         "nested_field" "picklist_value")
# Move files from $APP_MODELS_PATH to $COMPONENT_MODELS_PATH
for model in "${asset_models[@]}"; do
  mv -v "${APP_MODELS_PATH}/${model}.rb" "${COMPONENT_MODELS_PATH}"
done

#---Move filters---
mkdir -p "${COMPONENT_MODELS_PATH}/filters"
mv -v "${APP_MODELS_PATH}/filters/custom_asset_filter.rb" "${COMPONENT_MODELS_PATH}/filters"
mv -v "${APP_MODELS_PATH}/filters/default_asset_filter.rb" "${COMPONENT_MODELS_PATH}/filters"
mv -v "${APP_MODELS_PATH}/filters/asset_personalised_columns_view.rb" "${COMPONENT_MODELS_PATH}/filters"

#--concerns---
mkdir -p "${COMPONENT_PATH}/app/models/concerns/asset"
mv -v "app/models/concerns/cmdb/asset_lookup_field_methods.rb" "${COMPONENT_PATH}/app/models/concerns/asset"

grep --include=\*.rb -rlw "Concerns::Cmdb::AssetLookupFieldMethods" "${COMPONENT_PATH}" | xargs sed -i '' "s;[[:<:]]Concerns::Cmdb::AssetLookupFieldMethods[[:>:]];Asset::AssetLookupFieldMethods;g"

#---config_item acts_as_api---
mkdir -p "${COMPONENT_PATH}/app/models/cmdb/config_item"
mv -v "app/models/cmdb/config_item/acts_as_api.rb" "${COMPONENT_PATH}/app/models/cmdb/config_item"

#--ci_type_field asset_workflow--
mkdir -p "${COMPONENT_PATH}/app/models/cmdb/ci_type_field"
mv -v "app/models/cmdb/ci_type_field/asset_workflow.rb" "${COMPONENT_PATH}/app/models/cmdb/ci_type_field"

#---------------------------------V1 Controllers----------------------------------------------------------
echo "Moving ${COMPONENT_NAME} Controller Files"
## Controllers
APP_CONTROLLERS_PATH="app/controllers/cmdb/"
readonly APP_CONTROLLERS_PATH
COMPONENT_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/cmdb"
readonly COMPONENT_CONTROLLERS_PATH

mkdir -p "${COMPONENT_CONTROLLERS_PATH}"

# Declare controllers files to be moved from $APP_CONTROLLERS_PATH
declare -a asset_controllers=("items" "asset_personalised_columns_views" "barcode" "items_import"
                              "expenses" "components" "requests" "ci_types" "ci_type_fields")

# Move files from $APP_CONTROLLERS_PATH to $COMPONENT_CONTROLLERS_PATH
for controller in "${asset_controllers[@]}"; do
  mv -v "${APP_CONTROLLERS_PATH}${controller}_controller.rb" "${COMPONENT_CONTROLLERS_PATH}"
done

mv -v "app/controllers/ci_export_controller.rb" "${COMPONENT_PATH}/app/controllers"

mkdir -p "${COMPONENT_PATH}/app/controllers/wf"
mv -v "app/controllers/wf/asset_filter_controller.rb" "${COMPONENT_PATH}/app/controllers/wf"

mkdir -p "${COMPONENT_PATH}/app/controllers/mobile/cmdb"
mv -v "app/controllers/mobile/cmdb/items_controller.rb" "${COMPONENT_PATH}/app/controllers/mobile/cmdb"

#---------------------------------Views--------------------------------------------------------------------
echo "Moving ${COMPONENT_NAME} erb View files"
# Move asset erb files
# Note: This could be done before replacing named path, but partials are rendered from main app controllers.
mkdir -p "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/items" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/items_import" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/expenses" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/components" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/ci_types" "${COMPONENT_PATH}/app/views/cmdb"
mv -v "app/views/cmdb/ci_type_fields" "${COMPONENT_PATH}/app/views/cmdb"

mkdir -p "${COMPONENT_PATH}/app/views/wf"
mv -v "app/views/wf/asset_filter" "${COMPONENT_PATH}/app/views/wf"

# API Views
mkdir -p "${COMPONENT_PATH}/app/views/asset"
mv -v "api/app/views/cmdb/assets" "${COMPONENT_PATH}/app/views/asset"
mv -v "api/app/views/cmdb/asset_types" "${COMPONENT_PATH}/app/views/asset"
mv -v "api/app/views/cmdb/asset_type_fields" "${COMPONENT_PATH}/app/views/asset"

# API view references
for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "cmdb/assets/show" "$directory" | xargs sed -i '' "s;[[:<:]]cmdb/assets/show[[:>:]];asset/assets/show;g"
  grep --include=\*.rb -rlw "cmdb/asset_types/show" "$directory" | xargs sed -i '' "s;[[:<:]]cmdb/asset_types/show[[:>:]];asset/asset_types/show;g"
done

#---------------------------------Config------------------------------------------------------------------
echo "Coping ${COMPONENT_NAME} Config file"
# Copy routes & privileges
cp -v scripts/files/asset/{routes.rb,privileges.rb} "${COMPONENT_PATH}/config"

#---------------------------------API-Controllers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} API controllers"
COMPONENT_API_CONTROLLERS_PATH="${COMPONENT_PATH}/app/controllers/asset"
readonly COMPONENT_API_CONTROLLERS_PATH

mkdir -p "${COMPONENT_API_CONTROLLERS_PATH}"
declare -a api_controllers=("relationship_maps" "assets" "relationships" "asset_types" "asset_type_fields")

for file in "${api_controllers[@]}"; do
  mv -v "api/app/controllers/cmdb/${file}_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}/"
  sed -i '' 's/ApiApplicationController/Asset::ApplicationController/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
  sed -i '' 's/class Cmdb/class Asset/;' "${COMPONENT_API_CONTROLLERS_PATH}/${file}_controller.rb"
done

#---concerns------
mkdir -p "${COMPONENT_PATH}/app/controllers/concerns/asset"
mv -v "api/app/controllers/concerns/cmdb/relationship_concern.rb" "${COMPONENT_PATH}/app/controllers/concerns/asset"
sed -i '' 's/module Concerns::Cmdb::/module Asset::/;' "${COMPONENT_PATH}/app/controllers/concerns/asset/relationship_concern.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Concerns::Cmdb::RelationshipConcern" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::Cmdb::RelationshipConcern[[:>:]];Asset::RelationshipConcern;g"
done

#----------------------application_controller--------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} application_controller"
#Move cmdb/asset/application_controller to asset/application_controller
mv -v "${COMPONENT_CONTROLLERS_PATH}/asset/application_controller.rb" "${COMPONENT_API_CONTROLLERS_PATH}"
#Set namespace as 'Asset' for 'ApplicationController'
sed -i '' 's/module Cmdb::Asset/module Asset/;' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

sed -i '' '/[[:<:]]ApiApplicationController[[:>:]]/ a\
  \    include Asset::Engine.routes.url_helpers
  ' "${COMPONENT_API_CONTROLLERS_PATH}/application_controller.rb"

#---------------------------------Blueprints------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} blueprint files"
COMPONENT_BLUEPRINT_PATH="${COMPONENT_PATH}/app/blueprints/asset"
readonly COMPONENT_BLUEPRINT_PATH
mkdir -p "${COMPONENT_BLUEPRINT_PATH}"

declare -a blueprints=("config_item" "relationship" "component" "request" "relationship_map_fetch_nodes"
                       "relationship_node_detail" "ci_type" "ci_type_field" "asset_type_fields" "asset_nested_fields"
                       "nested_field")

for blueprint in "${blueprints[@]}"; do
  mv -v "app/blueprints/cmdb/${blueprint}_blueprint.rb" "${COMPONENT_BLUEPRINT_PATH}"
  sed -i '' 's/class Cmdb::/class Asset::/;' "${COMPONENT_BLUEPRINT_PATH}/${blueprint}_blueprint.rb"
done

mv -v "app/blueprints/cmdb/relationship_central_association_transformer.rb" "${COMPONENT_BLUEPRINT_PATH}"
sed -i '' 's/class Cmdb::/class Asset::/;' "${COMPONENT_BLUEPRINT_PATH}/relationship_central_association_transformer.rb"

for directory in "${directories[@]}"; do
  # Blueprints
  grep --include=\*.rb -rlw "Cmdb::ConfigItemBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ConfigItemBlueprint[[:>:]];Asset::ConfigItemBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipBlueprint[[:>:]];Asset::RelationshipBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::RequestBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RequestBlueprint[[:>:]];Asset::RequestBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::ComponentBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ComponentBlueprint[[:>:]];Asset::ComponentBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipMapFetchNodesBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipMapFetchNodesBlueprint[[:>:]];Asset::RelationshipMapFetchNodesBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipNodeDetailBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipNodeDetailBlueprint[[:>:]];Asset::RelationshipNodeDetailBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipCentralAssociationTransformer" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipCentralAssociationTransformer[[:>:]];Asset::RelationshipCentralAssociationTransformer;g"
  grep --include=\*.rb -rlw "Cmdb::CiTypeBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CiTypeBlueprint[[:>:]];Asset::CiTypeBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::CiTypeFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CiTypeFieldBlueprint[[:>:]];Asset::CiTypeFieldBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::AssetTypeFieldsBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetTypeFieldsBlueprint[[:>:]];Asset::AssetTypeFieldsBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::AssetNestedFieldsBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetNestedFieldsBlueprint[[:>:]];Asset::AssetNestedFieldsBlueprint;g"
  grep --include=\*.rb -rlw "Cmdb::NestedFieldBlueprint" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::NestedFieldBlueprint[[:>:]];Asset::NestedFieldBlueprint;g"
done

#---------------------------------Constants-------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} constants files"

COMPONENT_CONSTANTS_PATH="${COMPONENT_PATH}/app/constants/asset"
readonly COMPONENT_CONSTANTS_PATH
mkdir -p "${COMPONENT_CONSTANTS_PATH}"

declare -a constants=("asset" "relationship" "asset_type")
for constant in "${constants[@]}"; do
  mv -v "api/app/constants/cmdb/${constant}_constants.rb" "${COMPONENT_CONSTANTS_PATH}"
  sed -i '' 's/module Cmdb::/module Asset::/;' "${COMPONENT_CONSTANTS_PATH}/${constant}_constants.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::AssetConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetConstants[[:>:]];Asset::AssetConstants;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipConstants[[:>:]];Asset::RelationshipConstants;g"
  grep --include=\*.rb -rlw "Cmdb::AssetTypeConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetTypeConstants[[:>:]];Asset::AssetTypeConstants;g"
done

#---------------------------------Decorators------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} decorator files"
mkdir -p "${COMPONENT_PATH}/app/decorators/asset"

mv -v "api/app/decorators/cmdb/asset_decorator.rb" "${COMPONENT_PATH}/app/decorators/asset"
sed -i '' 's/module Cmdb/module Asset/;' "${COMPONENT_PATH}/app/decorators/asset/asset_decorator.rb"

mv -v "api/app/decorators/cmdb/asset_type_decorator.rb" "${COMPONENT_PATH}/app/decorators/asset"
sed -i '' 's/module Cmdb/module Asset/;' "${COMPONENT_PATH}/app/decorators/asset/asset_type_decorator.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::AssetDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetDecorator[[:>:]];Asset::AssetDecorator;g"
  grep --include=\*.rb -rlw "Cmdb::AssetTypeDecorator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetTypeDecorator[[:>:]];Asset::AssetTypeDecorator;g"
done
#---------------------------------Delegators------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} delegators files"

COMPONENT_DELEGATOR_PATH="${COMPONENT_PATH}/app/delegators/asset"
readonly COMPONENT_DELEGATOR_PATH
mkdir -p "${COMPONENT_DELEGATOR_PATH}"

declare -a delegators=("asset" "relationship" "asset_type")
for delegator in "${delegators[@]}"; do
  mv -v "api/app/delegators/cmdb/${delegator}_delegator.rb" "${COMPONENT_DELEGATOR_PATH}"
  sed -i '' 's/class Cmdb::/class Asset::/;' "${COMPONENT_DELEGATOR_PATH}/${delegator}_delegator.rb"
done

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::AssetDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetDelegator[[:>:]];Asset::AssetDelegator;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipDelegator[[:>:]];Asset::RelationshipDelegator;g"
  grep --include=\*.rb -rlw "Cmdb::AssetTypeDelegator" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetTypeDelegator[[:>:]];Asset::AssetTypeDelegator;g"
done

#---------------------------------Helpers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} helper files"
COMPONENT_HELPER_PATH="${COMPONENT_PATH}/app/helpers/cmdb"
readonly COMPONENT_HELPER_PATH
mkdir -p "${COMPONENT_HELPER_PATH}"

declare -a helpers=("items" "components" "expenses" "items_import" "ci_types" "ci_type_fields")
for helper in "${helpers[@]}"; do
  mv -v "app/helpers/cmdb/${helper}_helper.rb" "${COMPONENT_HELPER_PATH}"
done

COMPONENT_WF_HELPER_PATH="${COMPONENT_PATH}/app/helpers/wf"
readonly COMPONENT_WF_HELPER_PATH
mkdir -p "${COMPONENT_WF_HELPER_PATH}"
mv -v "app/helpers/wf/asset_filter_helper.rb" "${COMPONENT_WF_HELPER_PATH}"

#---------------------------------Validations-----------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} validation files"
mkdir -p "${COMPONENT_PATH}/app/validations/asset"

declare -a validations=("asset_filter" "asset" "relationship_filter" "relationship_map_filter"
                        "asset_type_field" "asset_type_filter")
for validation in "${validations[@]}"; do
  mv -v "api/app/validations/cmdb/${validation}_validation.rb" "${COMPONENT_PATH}/app/validations/asset"
  sed -i '' 's/class Cmdb::/class Asset::/;' "${COMPONENT_PATH}/app/validations/asset/${validation}_validation.rb"
done

# Helpers::Cmdb::AssetFilterValidationHelper
mv -v "api/app/validations/helpers/cmdb/asset_filter_validation_helper.rb" "${COMPONENT_PATH}/lib/asset"
sed -i '' 's/module Helpers::Cmdb::/module Asset::/;' "${COMPONENT_PATH}/lib/asset/asset_filter_validation_helper.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Helpers::Cmdb::AssetFilterValidationHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Helpers::Cmdb::AssetFilterValidationHelper[[:>:]];Asset::AssetFilterValidationHelper;g"
  grep --include=\*.rb -rlw "Cmdb::AssetFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetFilterValidation[[:>:]];Asset::AssetFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::AssetValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetValidation[[:>:]];Asset::AssetValidation;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipFilterValidation[[:>:]];Asset::RelationshipFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipMapFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipMapFilterValidation[[:>:]];Asset::RelationshipMapFilterValidation;g"
  grep --include=\*.rb -rlw "Cmdb::AssetTypeFieldValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetTypeFieldValidation[[:>:]];Asset::AssetTypeFieldValidation;g"
  grep --include=\*.rb -rlw "Cmdb::AssetTypeFilterValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetTypeFilterValidation[[:>:]];Asset::AssetTypeFilterValidation;g"
done

#---------------------------------Drops------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} drop files"

mkdir -p "${COMPONENT_PATH}/app/drops/asset"
mv -v "app/drops/cmdb/config_item_drop.rb" "${COMPONENT_PATH}/app/drops/asset"
sed -i '' 's/class Cmdb::/class Asset::/;' "${COMPONENT_PATH}/app/drops/asset/config_item_drop.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::ConfigItemDrop" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ConfigItemDrop[[:>:]];Asset::ConfigItemDrop;g"
done

#---------------------------------Workers------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} Worker files"
COMPONENT_WORKER_PATH="${COMPONENT_PATH}/app/workers/asset"
readonly COMPONENT_WORKER_PATH
mkdir -p "${COMPONENT_WORKER_PATH}"

cp -v "app/workers/destroy_cmdb_config_items.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class DestroyCmdbConfigItems/class Asset::DestroyCmdbConfigItems/;' "${COMPONENT_WORKER_PATH}/destroy_cmdb_config_items.rb"
cp -v "app/workers/destroy_ci_relationships.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class DestroyCiRelationships/class Asset::DestroyCiRelationships/;' "${COMPONENT_WORKER_PATH}/destroy_ci_relationships.rb"
cp -v "app/workers/export/ci_exporter.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Export::CiExporter/class Asset::CiExporter/;' "${COMPONENT_WORKER_PATH}/ci_exporter.rb"
cp -v "app/workers/cmdb/asset_bulk_update_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Cmdb::AssetBulkUpdateWorker/class Asset::AssetBulkUpdateWorker/;' "${COMPONENT_WORKER_PATH}/asset_bulk_update_worker.rb"
cp -v "app/workers/async_api_jobs/relationship_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class AsyncApiJobs::/class Asset::/;' "${COMPONENT_WORKER_PATH}/relationship_worker.rb"
cp -v "app/workers/async_api_jobs/relationship_map_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class AsyncApiJobs::/class Asset::/;' "${COMPONENT_WORKER_PATH}/relationship_map_worker.rb"
cp -v "app/workers/import/config_items_import.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Import::/class Asset::/;' "${COMPONENT_WORKER_PATH}/config_items_import.rb"
cp -v "app/workers/import/config_items_import_worker.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class Import::/class Asset::/;' "${COMPONENT_WORKER_PATH}/config_items_import_worker.rb"

cp -v "app/workers/asset_notification.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class AssetNotification/class Asset::AssetNotification/;' "${COMPONENT_WORKER_PATH}/asset_notification.rb"

cp -v "app/workers/asset_notification_by_time_zone.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class AssetNotificationByTimeZone/class Asset::AssetNotificationByTimeZone/;' "${COMPONENT_WORKER_PATH}/asset_notification_by_time_zone.rb"

cp -v "app/workers/update_managed_assets.rb" "${COMPONENT_WORKER_PATH}"
sed -i '' 's/class UpdateManagedAssets/class Asset::UpdateManagedAssets/;' "${COMPONENT_WORKER_PATH}/update_managed_assets.rb"

mkdir -p "${COMPONENT_WORKER_PATH}/cloud_discovery"
cp -v "app/workers/cmdb/cloud_discovery/assets_data_processor.rb" "${COMPONENT_WORKER_PATH}/cloud_discovery"
sed -i '' 's/class Cmdb::CloudDiscovery::AssetsDataProcessor/class Asset::CloudDiscovery::AssetsDataProcessor/;' "${COMPONENT_WORKER_PATH}/cloud_discovery/assets_data_processor.rb"

cp -v "app/workers/cmdb/cloud_discovery/cloud_discovery_data_poller.rb" "${COMPONENT_WORKER_PATH}/cloud_discovery"
sed -i '' 's/class Cmdb::CloudDiscovery::CloudDiscoveryDataPoller/class Asset::CloudDiscovery::CloudDiscoveryDataPoller/;' "${COMPONENT_WORKER_PATH}/cloud_discovery/cloud_discovery_data_poller.rb"

cp -v "app/workers/cmdb/cloud_discovery/initiate_cloud_discovery_poller.rb" "${COMPONENT_WORKER_PATH}/cloud_discovery"
sed -i '' 's/class Cmdb::CloudDiscovery::InitiateCloudDiscoveryPoller/class Asset::CloudDiscovery::InitiateCloudDiscoveryPoller/;' "${COMPONENT_WORKER_PATH}/cloud_discovery/initiate_cloud_discovery_poller.rb"

cp -v "app/workers/cmdb/cloud_discovery/relations_data_processor.rb" "${COMPONENT_WORKER_PATH}/cloud_discovery"
sed -i '' 's/class Cmdb::CloudDiscovery::RelationsDataProcessor/class Asset::CloudDiscovery::RelationsDataProcessor/;' "${COMPONENT_WORKER_PATH}/cloud_discovery/relations_data_processor.rb"

# cannot do global find and replace because of no namespace.
sed -i '' 's/DestroyCmdbConfigItems/Asset::DestroyCmdbConfigItems/;' "${COMPONENT_CONTROLLERS_PATH}/items_controller.rb"
sed -i '' 's/DestroyCiRelationships/Asset::DestroyCiRelationships/;' "${COMPONENT_API_CONTROLLERS_PATH}/relationships_controller.rb"
sed -i '' 's/Export::CiExporter/Asset::CiExporter/;' "app/workers/export/base.rb"
sed -i '' 's/Cmdb::AssetBulkUpdateWorker/Asset::AssetBulkUpdateWorker/;' "app/models/itil/probe.rb"
sed -i '' 's/AsyncApiJobs::RelationshipWorker/Asset::RelationshipWorker/;' "${COMPONENT_API_CONTROLLERS_PATH}/relationships_controller.rb"
sed -i '' 's/AsyncApiJobs::RelationshipMapWorker/Asset::RelationshipMapWorker/;' "${COMPONENT_API_CONTROLLERS_PATH}/relationship_maps_controller.rb"
sed -i '' 's/Import::ConfigItemsImport/Asset::ConfigItemsImport/;' "${COMPONENT_CONTROLLERS_PATH}/items_import_controller.rb"
sed -i '' 's/Import::ConfigItemsImportWorker/Asset::ConfigItemsImportWorker/;' "${COMPONENT_WORKER_PATH}/config_items_import.rb"
sed -i '' 's/(AssetNotification/(Asset::AssetNotification/;' "${COMPONENT_WORKER_PATH}/asset_notification_by_time_zone.rb"
sed -i '' 's/AssetNotificationByTimeZone/Asset::AssetNotificationByTimeZone/;' "app/controllers/fdadmin/scheduled_jobs_controller.rb"
sed -i '' 's/UpdateManagedAssets/Asset::UpdateManagedAssets/;' "app/models/features/cmdb_feature.rb"

sed -i '' 's/Cmdb::CloudDiscovery::AssetsDataProcessor/Asset::CloudDiscovery::AssetsDataProcessor/;' "${COMPONENT_WORKER_PATH}/cloud_discovery/cloud_discovery_data_poller.rb"
sed -i '' 's/Cmdb::CloudDiscovery::AssetsDataProcessor/Asset::CloudDiscovery::AssetsDataProcessor/;' "spec/workers/cmdb/cloud_discovery_spec.rb"

sed -i '' 's/Cmdb::CloudDiscovery::RelationsDataProcessor/Asset::CloudDiscovery::RelationsDataProcessor/;' "${COMPONENT_WORKER_PATH}/cloud_discovery/cloud_discovery_data_poller.rb"
sed -i '' 's/Cmdb::CloudDiscovery::RelationsDataProcessor/Asset::CloudDiscovery::RelationsDataProcessor/;' "spec/workers/cmdb/cloud_discovery_spec.rb"

sed -i '' 's/Cmdb::CloudDiscovery::CloudDiscoveryDataPoller/Asset::CloudDiscovery::CloudDiscoveryDataPoller/;' "${COMPONENT_WORKER_PATH}/cloud_discovery/initiate_cloud_discovery_poller.rb"
sed -i '' 's/Cmdb::CloudDiscovery::CloudDiscoveryDataPoller/Asset::CloudDiscovery::CloudDiscoveryDataPoller/;' "spec/workers/cmdb/cloud_discovery_spec.rb"

sed -i '' 's/Cmdb::CloudDiscovery::InitiateCloudDiscoveryPoller/Asset::CloudDiscovery::InitiateCloudDiscoveryPoller/;' "app/controllers/fdadmin/scheduled_jobs_controller.rb"
sed -i '' 's/Cmdb::CloudDiscovery::InitiateCloudDiscoveryPoller/Asset::CloudDiscovery::InitiateCloudDiscoveryPoller/;' "spec/workers/cmdb/cloud_discovery_spec.rb"

#---------------------------------Library------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} lib files"

COMPONENT_LIB_PATH="${COMPONENT_PATH}/lib/asset"
readonly COMPONENT_LIB_PATH

declare -a lib_modules=("alias_name_handler" "asset_filter" "asset_filter_concern" "asset_filter_methods" "asset_personalised_columns_helper" "association_helper" "barcode_util" "ci_attribute_fetcher" "ci_level_attribute_fetcher" "ci_level_fields_constants" "common_handler" "component_constants" "config_item_validation" "ci_type_to_asset_type" "error" "ref_id_helper")
for lib_module in "${lib_modules[@]}"; do
  mv -v "lib/cmdb/${lib_module}.rb" "${COMPONENT_LIB_PATH}"
  sed -i '' 's/module Cmdb::/module Asset::/;' "${COMPONENT_LIB_PATH}/${lib_module}.rb"
done

declare -a lib_classes=("aws_items_import" "ci_level_fields_activities_service" "config_item_api_service" "consumable_items_import" "hardware_items_import" "items_import" "load_relationship" "relationship_handler" "search_assets" "asset_search_with_filter" "software_items_import" "custom_fields")
for lib_class in "${lib_classes[@]}"; do
  mv -v "lib/cmdb/${lib_class}.rb" "${COMPONENT_LIB_PATH}"
  sed -i '' 's/class Cmdb::/class Asset::/;' "${COMPONENT_LIB_PATH}/${lib_class}.rb"
done

mv -v "lib/cloud_discovery_data_constants.rb" "${COMPONENT_LIB_PATH}"

mv -v "lib/cmdb/services/process_save.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module Cmdb::Services::/module Asset::/;' "${COMPONENT_LIB_PATH}/process_save.rb"

mv -v "lib/cmdb/rel_map_helper.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module Cmdb/module Asset/;' "${COMPONENT_LIB_PATH}/rel_map_helper.rb"
sed -i '' 's/Cache::Memcache::Cmdb::RelationshipMap/::Cache::Memcache::Cmdb::RelationshipMap/;' "${COMPONENT_LIB_PATH}/rel_map_helper.rb"

mv -v "lib/cmdb/sanitizer_helper.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module Cmdb/module Asset/;' "${COMPONENT_LIB_PATH}/sanitizer_helper.rb"

mv -v "lib/itil/search/ci_elastic_search_methods.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module Itil::Search::/module Asset::/;' "${COMPONENT_LIB_PATH}/ci_elastic_search_methods.rb"

mv -v "lib/itil/ci_level_fields.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module Itil::/module Asset::/;' "${COMPONENT_LIB_PATH}/ci_level_fields.rb"

mkdir -p "${COMPONENT_LIB_PATH}/filters"
mv -v "app/models/cmdb/filters/constants.rb" "${COMPONENT_LIB_PATH}/filters"
sed -i '' 's/module Cmdb::/module Asset::/;' "${COMPONENT_LIB_PATH}/filters/constants.rb"

mkdir -p "${COMPONENT_LIB_PATH}/mobile"
mv -v "lib/mobile/controllers/cmdb/config_item.rb" "${COMPONENT_LIB_PATH}/mobile"
sed -i '' 's/module Mobile::Controllers::Cmdb::ConfigItem/module Asset::Mobile::ConfigItem/;' "${COMPONENT_LIB_PATH}/mobile/config_item.rb"

mv -v "api/lib/asset_load_objects_helper.rb" "${COMPONENT_LIB_PATH}"
sed -i '' 's/module AssetLoadObjectsHelper/module Asset::AssetLoadObjectsHelper/;' "${COMPONENT_LIB_PATH}/asset_load_objects_helper.rb"
sed -i '' 's/AssetLoadObjectsHelper/Asset::AssetLoadObjectsHelper/;' "${COMPONENT_API_CONTROLLERS_PATH}/assets_controller.rb"

mv -v "api/lib/asset_type_fields_helper.rb" "${COMPONENT_LIB_PATH}"
# this is taken care in global search and replace
# sed -i '' 's/module AssetTypeFieldsHelper/module Asset::AssetTypeFieldsHelper/;' "${COMPONENT_LIB_PATH}/asset_type_fields_helper.rb"

mkdir -p "${COMPONENT_LIB_PATH}/mobile"
mv -v "lib/cmdb/mobile/cmdb_helper.rb" "${COMPONENT_LIB_PATH}/mobile/cmdb_helper.rb"
sed -i '' 's/Cmdb::Mobile::CmdbHelper/Asset::Mobile::CmdbHelper/;' "${COMPONENT_LIB_PATH}/mobile/cmdb_helper.rb"

COMPONENT_LIB_CACHE_PATH="${COMPONENT_LIB_PATH}/cache"
readonly COMPONENT_LIB_CACHE_PATH
mkdir -p "${COMPONENT_LIB_CACHE_PATH}"

mv -v "lib/cache/memcache/cmdb/ci_type.rb" "${COMPONENT_LIB_CACHE_PATH}"
sed -i '' 's/module Cache::Memcache::Cmdb::CiType/module Asset::Cache::CiType/;' "${COMPONENT_LIB_CACHE_PATH}/ci_type.rb"

mv -v "lib/cache/memcache/cmdb/relationship_map.rb" "${COMPONENT_LIB_CACHE_PATH}"
sed -i '' 's/module Cache::Memcache::Cmdb::RelationshipMap/module Asset::Cache::RelationshipMap/;' "${COMPONENT_LIB_CACHE_PATH}/relationship_map.rb"

mkdir -p "${COMPONENT_LIB_CACHE_PATH}/filters"
mv -v "lib/cache/memcache/cmdb/filters/custom_asset_filter.rb" "${COMPONENT_LIB_CACHE_PATH}/filters"
sed -i '' 's/module Cache::Memcache::Cmdb::Filters::CustomAssetFilter/module Asset::Cache::Filters::CustomAssetFilter/;' "${COMPONENT_LIB_CACHE_PATH}/filters/custom_asset_filter.rb"

#--workers concerns
declare -a worker_concerns=("cloud_poller" "sqs_poller_registry")
for worker_concern in "${worker_concerns[@]}"; do
  mv -v "app/workers/concerns/${worker_concern}.rb" "${COMPONENT_LIB_PATH}"
  sed -i '' 's/module Concerns::/module Asset::/;' "${COMPONENT_LIB_PATH}/${worker_concern}.rb"
done

mkdir -p "${COMPONENT_LIB_PATH}/cloud_discovery"
mv -v "app/workers/cmdb/cloud_discovery/cloud_discovery_utilities.rb" "${COMPONENT_LIB_PATH}/cloud_discovery"
sed -i '' 's/module Cmdb::CloudDiscovery::CloudDiscoveryUtilities/module Asset::CloudDiscovery::CloudDiscoveryUtilities/;' "${COMPONENT_LIB_PATH}/cloud_discovery/cloud_discovery_utilities.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Concerns::CloudPoller" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::CloudPoller[[:>:]];Asset::CloudPoller;g"
  grep --include=\*.rb -rlw "Concerns::SqsPollerRegistry" "$directory" | xargs sed -i '' "s;[[:<:]]Concerns::SqsPollerRegistry[[:>:]];Asset::SqsPollerRegistry;g"
  grep --include=\*.rb -rlw "Cmdb::CloudDiscovery::CloudDiscoveryUtilities" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CloudDiscovery::CloudDiscoveryUtilities[[:>:]];Asset::CloudDiscovery::CloudDiscoveryUtilities;g"
  grep --include=\*.rb -rlw "Cmdb::AliasNameHandler" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AliasNameHandler[[:>:]];Asset::AliasNameHandler;g"
  grep --include=\*.rb -rlw "Cmdb::AssetFilter" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetFilter[[:>:]];Asset::AssetFilter;g"
  grep --include=\*.rb -rlw "Cmdb::AssetFilterConcern" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetFilterConcern[[:>:]];Asset::AssetFilterConcern;g"
  grep --include=\*.rb -rlw "Cmdb::AssetFilterMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetFilterMethods[[:>:]];Asset::AssetFilterMethods;g"
  grep --include=\*.rb -rlw "Cmdb::AssetPersonalisedColumnsHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetPersonalisedColumnsHelper[[:>:]];Asset::AssetPersonalisedColumnsHelper;g"
  grep --include=\*.rb -rlw "Cmdb::AssociationHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssociationHelper[[:>:]];Asset::AssociationHelper;g"
  grep --include=\*.rb -rlw "Cmdb::BarcodeUtil" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::BarcodeUtil[[:>:]];Asset::BarcodeUtil;g"
  grep --include=\*.rb -rlw "Cmdb::CiAttributeFetcher" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CiAttributeFetcher[[:>:]];Asset::CiAttributeFetcher;g"
  grep --include=\*.rb -rlw "Cmdb::CiLevelAttributeFetcher" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CiLevelAttributeFetcher[[:>:]];Asset::CiLevelAttributeFetcher;g"
  grep --include=\*.rb -rlw "Cmdb::CiLevelFieldsConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CiLevelFieldsConstants[[:>:]];Asset::CiLevelFieldsConstants;g"
  grep --include=\*.rb -rlw "Cmdb::CommonHandler" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CommonHandler[[:>:]];Asset::CommonHandler;g"
  grep --include=\*.rb -rlw "Cmdb::ComponentConstants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ComponentConstants[[:>:]];Asset::ComponentConstants;g"
  grep --include=\*.rb -rlw "Cmdb::ConfigItemValidation" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ConfigItemValidation[[:>:]];Asset::ConfigItemValidation;g"
  grep --include=\*.rb -rlw "Cmdb::CiLevelFieldsActivitiesService" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CiLevelFieldsActivitiesService[[:>:]];Asset::CiLevelFieldsActivitiesService;g"
  grep --include=\*.rb -rlw "Cmdb::ConfigItemApiService" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ConfigItemApiService[[:>:]];Asset::ConfigItemApiService;g"
  grep --include=\*.rb -rlw "Cmdb::ConsumableItemsImport" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ConsumableItemsImport[[:>:]];Asset::ConsumableItemsImport;g"
  grep --include=\*.rb -rlw "Cmdb::HardwareItemsImport" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::HardwareItemsImport[[:>:]];Asset::HardwareItemsImport;g"
  grep --include=\*.{rb,erb} -rlw "Cmdb::ItemsImport" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::ItemsImport[[:>:]];Asset::ItemsImport;g"
  grep --include=\*.rb -rlw "Cmdb::LoadRelationship" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::LoadRelationship[[:>:]];Asset::LoadRelationship;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipHandler" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipHandler[[:>:]];Asset::RelationshipHandler;g"
  grep --include=\*.rb -rlw "Cmdb::SearchAssets" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SearchAssets[[:>:]];Asset::SearchAssets;g"
  grep --include=\*.rb -rlw "Cmdb::AssetSearchWithFilter" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetSearchWithFilter[[:>:]];Asset::AssetSearchWithFilter;g"
  grep --include=\*.rb -rlw "Cmdb::SoftwareItemsImport" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SoftwareItemsImport[[:>:]];Asset::SoftwareItemsImport;g"
  grep --include=\*.rb -rlw "Cmdb::Services::ProcessSave" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::Services::ProcessSave[[:>:]];Asset::ProcessSave;g"
  grep --include=\*.rb -rlw "Cmdb::RelMapHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelMapHelper[[:>:]];Asset::RelMapHelper;g"
  grep --include=\*.rb -rlw "Cmdb::SanitizerHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::SanitizerHelper[[:>:]];Asset::SanitizerHelper;g"
  grep --include=\*.rb -rlw "Itil::Search::CIElasticSearchMethods" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::Search::CIElasticSearchMethods[[:>:]];Asset::CIElasticSearchMethods;g"
  grep --include=\*.rb -rlw "Itil::CiLevelFields" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::CiLevelFields[[:>:]];Asset::CiLevelFields;g"
  grep --include=\*.rb -rlw "AssetTypeFieldsHelper" "$directory" | xargs sed -i '' "s;[[:<:]]AssetTypeFieldsHelper[[:>:]];Asset::AssetTypeFieldsHelper;g"
  grep --include=\*.rb -rlw "Cache::Memcache::Cmdb::CiType" "$directory" | xargs sed -i '' "s;[[:<:]]Cache::Memcache::Cmdb::CiType[[:>:]];Asset::Cache::CiType;g"
  grep --include=\*.rb -rlw "Cache::Memcache::Cmdb::RelationshipMap" "$directory" | xargs sed -i '' "s;[[:<:]]Cache::Memcache::Cmdb::RelationshipMap[[:>:]];Asset::Cache::RelationshipMap;g"
  grep --include=\*.rb -rlw "Cache::Memcache::Cmdb::Filters::CustomAssetFilter" "$directory" | xargs sed -i '' "s;[[:<:]]Cache::Memcache::Cmdb::Filters::CustomAssetFilter[[:>:]];Asset::Cache::Filters::CustomAssetFilter;g"
  grep --include=\*.{rb,erb} -rlw "Cmdb::CITypeToAssetType" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CITypeToAssetType[[:>:]];Asset::CITypeToAssetType;g"
  grep --include=\*.rb -rlw "Cmdb::CustomFields" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CustomFields[[:>:]];Asset::CustomFields;g"
  grep --include=\*.rb -rlw "Cmdb::Error" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::Error[[:>:]];Asset::Error;g"
  grep --include=\*.rb -rlw "Cmdb::RefIdHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RefIdHelper[[:>:]];Asset::RefIdHelper;g"
  grep --include=\*.rb -rlw "CloudDiscoveryDataConstants" "$directory" | xargs sed -i '' "s;[[:<:]]CloudDiscoveryDataConstants[[:>:]];Asset::CloudDiscoveryDataConstants;g"
  grep --include=\*.rb -rlw "Cmdb::Filters::Constants" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::Filters::Constants[[:>:]];Asset::Filters::Constants;g"
  grep --include=\*.rb -rlw "Mobile::Controllers::Cmdb::ConfigItem" "$directory" | xargs sed -i '' "s;[[:<:]]Mobile::Controllers::Cmdb::ConfigItem[[:>:]];Asset::Mobile::ConfigItem;g"
  grep --include=\*.rb -rlw "Cmdb::Mobile::CmdbHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::Mobile::CmdbHelper[[:>:]];Asset::Mobile::CmdbHelper;g"
done

#---------------------------------Rspec-----------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} spec files"

#--controller--
COMPONENT_SPEC_PATH="${COMPONENT_PATH}/spec/controllers/cmdb"
readonly COMPONENT_SPEC_PATH
mkdir -p "${COMPONENT_SPEC_PATH}"

# Move files from app spec to component spec
for controller in "${asset_controllers[@]}"; do
  mv -v "spec/controllers/cmdb/${controller}_controller_spec.rb" "${COMPONENT_SPEC_PATH}"
  sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_PATH}/${controller}_controller_spec.rb"
done

mv -v "spec/controllers/cmdb/relationship_map_spec.rb" "${COMPONENT_SPEC_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_PATH}/relationship_map_spec.rb"

mkdir -p "${COMPONENT_PATH}/spec/controllers/wf"
mv -v "spec/controllers/wf/asset_filter_controller_spec.rb" "${COMPONENT_PATH}/spec/controllers/wf"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_PATH}/spec/controllers/wf/asset_filter_controller_spec.rb"

mkdir -p "${COMPONENT_PATH}/spec/controllers/mobile/cmdb"
mv -v "spec/controllers/mobile/cmdb/items_controller_spec.rb" "${COMPONENT_PATH}/spec/controllers/mobile/cmdb"
sed -i '' "s~require 'spec_helper'~require_relative '../../../spec_helper'~g" "${COMPONENT_PATH}/spec/controllers/mobile/cmdb/items_controller_spec.rb"

mv -v "spec/controllers/ci_export_controller_spec.rb" "${COMPONENT_PATH}/spec/controllers"
sed -i '' "s~require 'spec_helper'~require_relative '../spec_helper'~g" "${COMPONENT_PATH}/spec/controllers/ci_export_controller_spec.rb"

#--worker--
COMPONENT_SPEC_WORKER_PATH="${COMPONENT_PATH}/spec/workers/asset"
readonly COMPONENT_SPEC_WORKER_PATH
mkdir -p "${COMPONENT_SPEC_WORKER_PATH}"

mv -v "spec/workers/async_api_jobs/relationship_worker_spec.rb" "${COMPONENT_SPEC_WORKER_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_WORKER_PATH}/relationship_worker_spec.rb"
sed -i '' "s~AsyncApiJobs::RelationshipWorker~Asset::RelationshipWorker~g" "${COMPONENT_SPEC_WORKER_PATH}/relationship_worker_spec.rb"

mv -v "spec/workers/async_api_jobs/relationship_map_worker_spec.rb" "${COMPONENT_SPEC_WORKER_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_WORKER_PATH}/relationship_map_worker_spec.rb"
sed -i '' "s~AsyncApiJobs::RelationshipMapWorker~Asset::RelationshipMapWorker~g" "${COMPONENT_SPEC_WORKER_PATH}/relationship_map_worker_spec.rb"

mv -v "spec/workers/cmdb/cloud_discovery_spec.rb" "${COMPONENT_SPEC_WORKER_PATH}"
sed -i '' "s~require 'spec_helper'~require_relative '../../spec_helper'~g" "${COMPONENT_SPEC_WORKER_PATH}/cloud_discovery_spec.rb"
sed -i '' "s~require_relative 'cloud_discovery_spec_helper'~~g" "${COMPONENT_SPEC_WORKER_PATH}/cloud_discovery_spec.rb"
sed -i '' "s~Cmdb::CloudDiscoverySpecHelper~Asset::CloudDiscoverySpecHelper~g" "${COMPONENT_SPEC_WORKER_PATH}/cloud_discovery_spec.rb"
sed -i '' "s~Cmdb::CloudDiscoverySpec~Asset::CloudDiscoverySpec~g" "${COMPONENT_SPEC_WORKER_PATH}/cloud_discovery_spec.rb"

# helpers
COMPONENT_CMDB_SPEC_HELPER_PATH="${COMPONENT_PATH}/spec/helpers/asset"
mkdir -p "${COMPONENT_CMDB_SPEC_HELPER_PATH}"
declare -a rspec_helpers=("asset_personalised_columns_views" "asset_filter")

# Move files from app spec to component spec
for helper in "${rspec_helpers[@]}"; do
  mv -v "spec/support/itil/${helper}_helper.rb" "${COMPONENT_CMDB_SPEC_HELPER_PATH}"
  sed -i '' 's/module Itil/module Asset/;' "${COMPONENT_CMDB_SPEC_HELPER_PATH}/${helper}_helper.rb"
done

mv -v "spec/workers/cmdb/cloud_discovery_spec_helper.rb" "${COMPONENT_CMDB_SPEC_HELPER_PATH}"
sed -i '' 's/module Cmdb/module Asset/;' "${COMPONENT_CMDB_SPEC_HELPER_PATH}/cloud_discovery_spec_helper.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Itil::AssetPersonalisedColumnsViewsHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::AssetPersonalisedColumnsViewsHelper[[:>:]];Asset::AssetPersonalisedColumnsViewsHelper;g"
  grep --include=\*.rb -rlw "Itil::AssetFilterHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Itil::AssetFilterHelper[[:>:]];Asset::AssetFilterHelper;g"
  grep --include=\*.rb -rlw "Cmdb::CloudDiscoverySpecHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::CloudDiscoverySpecHelper[[:>:]];Asset::CloudDiscoverySpecHelper;g"
done

#--spec_helper.rb--
sed -i '' '4i\
Dir["#{Rails.root}/components/asset/spec/helpers/**/*.rb"].each { |file| require file }' "${COMPONENT_PATH}/spec/spec_helper.rb"
sed -i '' '4G' "${COMPONENT_PATH}/spec/spec_helper.rb"

#---------------------------------Minitest---------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} minitest files"

#--controller--
COMPONENT_TEST_PATH="${COMPONENT_PATH}/test/controllers/asset"
readonly COMPONENT_TEST_PATH
mkdir -p "${COMPONENT_TEST_PATH}"

declare -a test_controllers=("assets" "relationships" "relationship_maps" "asset_types" "asset_type_fields")
for file in "${test_controllers[@]}"; do
  mv -v "test/api/functional/cmdb/${file}_controller_test.rb" "${COMPONENT_TEST_PATH}/"
  sed -i '' 's/ActionController::TestCase/Asset::TestCase/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
  sed -i '' 's/module Cmdb/module Asset/;' "${COMPONENT_TEST_PATH}/${file}_controller_test.rb"
done

#--helpers--
COMPONENT_TEST_HELPER_PATH="${COMPONENT_PATH}/test/helpers/asset"
readonly COMPONENT_TEST_HELPER_PATH
mkdir -p "${COMPONENT_TEST_HELPER_PATH}"

#--test_helper.rb--
sed -i '' 's/module Cmdb::Asset/module Asset/;' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4i\
Dir["#{Rails.root}/components/asset/test/helpers/**/*.rb"].each { |file| require file }' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '4G' "${COMPONENT_PATH}/test/test_helper.rb"

sed -i '' '5i\
require "#{Rails.root}/components/contract/test/helpers/contract/contracts_test_helper.rb"' "${COMPONENT_PATH}/test/test_helper.rb"
sed -i '' '5G' "${COMPONENT_PATH}/test/test_helper.rb"

declare -a test_helpers=("assets" "relationships" "asset_types" "asset_type_fields")
for file in "${test_helpers[@]}"; do
  mv -v "test/api/helpers/cmdb/${file}_test_helper.rb" "${COMPONENT_TEST_HELPER_PATH}/"
  sed -i '' 's/module Cmdb::/module Asset::/;' "${COMPONENT_TEST_HELPER_PATH}/${file}_test_helper.rb"
done

sed -i '' 's+require_relative "../service_bot/service_bot_test_helper.rb"+require_relative "../../../../../test/api/helpers/service_bot/service_bot_test_helper.rb"+;' "${COMPONENT_TEST_HELPER_PATH}/relationships_test_helper.rb"

for directory in "${directories[@]}"; do
  grep --include=\*.rb -rlw "Cmdb::AssetsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetsTestHelper[[:>:]];Asset::AssetsTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::RelationshipsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::RelationshipsTestHelper[[:>:]];Asset::RelationshipsTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::AssetTypesTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetTypesTestHelper[[:>:]];Asset::AssetTypesTestHelper;g"
  grep --include=\*.rb -rlw "Cmdb::AssetTypeFieldsTestHelper" "$directory" | xargs sed -i '' "s;[[:<:]]Cmdb::AssetTypeFieldsTestHelper[[:>:]];Asset::AssetTypeFieldsTestHelper;g"
done

#---------------------------------Migrations------------------------------------------------------------------
echo "Processing ${COMPONENT_NAME} migration files"
APP_MIGRATE_PATH="db/migrate"

COMPONENT_MIGRATE_PATH="${COMPONENT_PATH}/db/migrate"
mkdir -p "${COMPONENT_MIGRATE_PATH}"

declare -a asset_migrations=(
"20130813132310_create_cmdb_config_items.rb"
"20130813133955_create_cmdb_ci_level__0_fields.rb"
"20130813134143_create_cmdb_ci_level__1_fields.rb"
"20130813134352_create_cmdb_ci_level__2_fields.rb"
"20130813134620_create_cmdb_ci_level__3_fields.rb"
"20130813134811_create_cmdb_ci_level__4_fields.rb"
"20130820104213_create_cmdb_components.rb"
"20130823045948_create_cmdb_ci_relationships.rb"
"20130912062412_add_user_department_to_ci.rb"
"20130919112953_add_author_to_ci.rb"
"20130925062540_update_description_of_config_items.rb"
"20130925090811_remove_vendor_id_from_config_items.rb"
"20131004055031_add_agent_id_to_config_item.rb"
"20131024054603_change_columns_in_ci_relationships.rb"
"20131028070303_config_item_schema_changes.rb"
"20131107144617_add_display_id_to_config_items.rb"
"20131118144515_add_unique_index_for_ci_name.rb"
"20131219052314_remove_columns_from_cmdb_level_fields.rb"
"20140306105672_create_cmdb_software.rb"
"20140328060221_add_alias_name_to_ci.rb"
"20140602143627_add_depreciation_details_to_config_items.rb"
"20141115060634_add_index_to_ci_level0_fields.rb"
"20141126103953_create_cmdb_virtual_machines.rb"
"20150602135714_add_is_manual_column_to_ci_relationships.rb"
"20160802124718_change_data_set_of_components_to_medium_text.rb"
"20161228103421_add_usage_type_to_cmdb_config_item.rb"
"20170105112255_change_author_type_config_item.rb"
"20170704125133_trash_software_of_trashed_computers.rb"
"20170824085701_add_asset_tag_to_cmdb_config_item.rb"
"20170905100123_migrate_asset_tag_from_level0_to_default_properties.rb"
"20171013055813_nullify_asset_tag_for_non_hardware_cis.rb"
"20181009055607_add_group_to_config_item.rb"
"20190909104409_add_wf_event_id_to_cmdb_config_items.rb"
"20191118090129_add_index_to_cmdb_ci_level_1_fields.rb"
"20191118090151_add_index_to_cmdb_ci_level_2_fields.rb"
"20200303094743_add_unique_index_to_config_item_display_id.rb"
"20210407182516_add_deleted_to_cmdb_ci_relationships.rb"
"20130813125334_create_cmdb_ci_types.rb"
"20131008113225_add_ref_id_to_ci_types.rb"
"20131024052343_ci_type_schema_changes.rb"
"20170926062429_add_disabled_column_to_cmdb_ci_type.rb"
"20140530075530_remove_root_id_from_cmdb.rb"
"20140217060759_cmdb_schema_changes.rb"
"20140529064100_add_roots_ref_id_to_cmdb.rb"
"20150327073645_add_cloud_ci_type.rb"
"20160210091011_alter_ci_type_ref_ids.rb"
"20160218130429_add_unique_ref_id_index_to_ci_type.rb"
"20141203073549_update_vmware_ci_type.rb"
"20140530070500_populate_alias_name_for_ci.rb"
"20171004071027_mark_asset_tag_level_field_deleted.rb"
"20210730063555_update_default_value_for_ci_type_id_in_cmdb_ci_type_fields.rb"
"20141126131501_update_cmdb_cost_label.rb"
"20130813125902_create_cmdb_ci_type_fields.rb"
"20131024052811_ci_type_field_schema_changes.rb"
"20141006062419_update_cmdb_ci_type_fields_label.rb"
"20141208055114_add_uuid_field_to_computer.rb"
"20150305115546_add_hostname_ip_to_computer.rb"
"20180828125523_add_is_unique_field_to_cmdb_ci_type_fields.rb"
"20131230134540_add_rows_to_ci_type_fields.rb"
"20140507110536_add_default_ci_asset_state.rb"
"20180704174829_add_ip_address_and_last_login_user_in_computer_ci.rb"
"20160203052838_add_snmp_ci_type.rb"
"20141209063729_add_custom_os_names_picklist_values.rb"
"20140425065428_create_cmdb_ci_type_field_values.rb"
"20190513091527_translate_state_names_to_english.rb"
"20190425131109_add_reserved_to_asset_state.rb"
"20131024053239_create_cmdb_nested_fields.rb"
"20130813144102_create_cmdb_picklist_values.rb"
"20130910094409_add_product_vendor_id.rb"
"20140226054834_add_location_to_config_items.rb"
"20140120050059_add_expiry_notified_to_cmdb_config_items.rb"
"20140128064511_add_trashed_column_to_config_items.rb"
)

for migration in "${asset_migrations[@]}"; do
  mv -v "${APP_MIGRATE_PATH}/${migration}" "${COMPONENT_MIGRATE_PATH}"
done

sed -i '' 's~./db/migrate/20190513091527_translate_state_names_to_english~./components/asset/db/migrate/20190513091527_translate_state_names_to_english~;' "${COMPONENT_MIGRATE_PATH}/20190513091527_translate_state_names_to_english.rb"
sed -i '' 's~./db/migrate/20190425131109_add_reserved_to_asset_state~./components/asset/db/migrate/20190425131109_add_reserved_to_asset_state~;' "${COMPONENT_MIGRATE_PATH}/20190425131109_add_reserved_to_asset_state.rb"

#---------------------------------Fixtures------------------------------------------------------------------
APP_FIXTURES_PATH="db/itil/fixtures"

COMPONENT_FIXTURES_PATH="${COMPONENT_PATH}/db/fixtures"
mkdir -p "${COMPONENT_FIXTURES_PATH}"

cp -v "${APP_FIXTURES_PATH}/850_cmdb_ci_types.rb" "${COMPONENT_FIXTURES_PATH}"
cp -v "${APP_FIXTURES_PATH}/855_cmdb_ci_type_fields.rb" "${COMPONENT_FIXTURES_PATH}"
cp -v "${APP_FIXTURES_PATH}/874_ci_asset_states.rb" "${COMPONENT_FIXTURES_PATH}"
cp -v "${APP_FIXTURES_PATH}/875_sample_ci.rb" "${COMPONENT_FIXTURES_PATH}"

#---------------------------------Asset component over------------------------------------------------------------------
#---------------------------------Git add----------------------------------------------------------------
git add components
