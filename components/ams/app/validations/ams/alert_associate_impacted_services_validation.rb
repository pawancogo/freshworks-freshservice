# frozen_string_literal: true
module Ams
  class AlertAssociateImpactedServicesValidation < ApiValidation
    attr_accessor :alerts_assets_map

    validates :alerts_assets_map, data_type: { rules: Array, allow_nil: false }, length: { minimum: 1, maximum: 5}, array: { data_type: { rules: Hash }, hash: {
      alert_id: { data_type: { rules: Integer, allow_nil: false, required: true} },
      root_asset_display_id: { data_type: { rules: Integer, allow_nil: true } },
      root_asset_display_name: { data_type: { rules: String, allow_nil: true } },
      level: { custom_numericality: { only_integer: true, greater_than: 0, less_than: 6 } }
    } }
    validate :validate_alert_asset_map_values

    private

    def validate_alert_asset_map_values
      alerts_assets_map.each do |alert_map|
        perform_parameter_required_attributes_validation(alert_map)
      end
    end

    def perform_parameter_required_attributes_validation(alert_map)
      errors.add(:alert_assets_map, message: 'Inadequate assets information supplied') if alert_map[:root_asset_display_id].blank? && alert_map[:root_asset_display_name].blank?
    end
  end
end
