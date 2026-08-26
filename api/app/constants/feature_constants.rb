# if there is only one feature simply assign it to corresponding constant and if more than one use array to assign.
module FeatureConstants
  TIME_ENTRIES = :timesheets
  PRODUCTS = :multi_product
  CMDB = :cmdb
  LICENSES = [:contract, :cmdb]
  ITAM_LICENSES = [:contract, :hardware_asset_management]
  FRESHVISUALS = :freshvisuals
  FULFILL_ASSETS = [:cmdb, :service_catalog]
  FULFILL_ITAM_ASSETS = [:hardware_asset_management, :service_catalog]
  FULFILL_ITAM_SOFTWARE = [:software_asset_management, :service_catalog]
  SERVICE_CATALOG = :service_catalog
  # Any of the features in SAAS_MANAGEMENT feature list will be there, only if :cmdb is enabled.
  SAAS_MANAGEMENT = [:saas_app_management, :saas_app_management_trial]
  # FeaturesController#filter based constants
  PERMITTED_PARAMS = %w(name).freeze
  MAX_FEATURES_ALLOWED = 10
end