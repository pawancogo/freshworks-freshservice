# frozen_string_literal: true
module ItamAdvancedFilterConstants
  ASSOCIATED_ITAM_CATEGORY_FIELDS = {
    devices: [
      { name: 'associated_itam_devices', field_type: 'default_associated_itam_devices'},
      { name: 'associated_itam_device_types', field_type: 'default_associated_itam_device_types'},
      { name: 'associated_itam_device_physicalsubtypes', field_type: 'default_associated_itam_device_physicalsubtypes'},
      { name: 'associated_itam_device_virtualsubtypes', field_type: 'default_associated_itam_device_virtualsubtypes'}
    ],
    assets: [
      { name: 'associated_itam_assets', field_type: 'default_associated_itam_assets'},
      { name: 'associated_itam_asset_types', field_type: 'default_associated_itam_asset_types'}
    ],
    resources: [
      { name: 'associated_itam_resources', field_type: 'default_associated_itam_resources'},
    ]
  }.deep_freeze

  ASSOCIATED_ITAM_AUTOCOMPLETE_FIELDS = %w(associated_itam_asset_types associated_itam_device_physicalsubtypes associated_itam_assets associated_itam_devices associated_itam_resources impacted_itam_business_services_types impacted_itam_business_services).deep_freeze
end
