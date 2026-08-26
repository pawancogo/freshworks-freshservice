# frozen_string_literal: true
module Itam
  module AssetAvailabilityParamsHelper
    def build_list_loaner_device_args(catalog_item, options = {})
      args = {
        usage_type: Catalog::ItemConstants::ITEM_TYPE_BY_KEY[2].to_s.capitalize,
        state: Catalog::ItemConstants::LOANER_ASSET_STATES
      }

      if catalog_item.physicalsubtype_id.present?
        args[:physicalsubtype_id] = catalog_item.physicalsubtype_id
      elsif catalog_item.device_type_id.present?
        args[:type_id] = catalog_item.device_type_id
      elsif catalog_item.hardware_model_id.present?
        args[:'hardware.id'] = catalog_item.hardware_model_id
      end
      args[:location_id] = options[:location_id] if options[:location_id].present?
      args[:name] = options[:name] if options[:name].present?
      args.each { |key, value| args[key] = value.to_i if key.to_s.ends_with?('_id') && value&.respond_to?(:to_i) }
      {filter: args}
    end
  end
end
