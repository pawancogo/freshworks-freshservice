# frozen_string_literal: true
module Asset
  module CloudDiscovery
    module CloudDiscoveryPayloadPreprocessor
      include Asset::CloudDiscovery::CloudDiscoveryUtilities

      def transform_asset(asset, payload_type)
        return asset unless write_to_hardware? && COMPUTE_ASSET_TYPES.include?(payload_type)
        transformed_asset = {}
        asset.map do |item|
          item_type = item[:type]
          item_data = item[:data]
          item_type_hierarchical_path, transformed_item_type = get_transformed_item_type(item_type, payload_type)

          # Seed processed items with transformed item types if not already seeded
          transformed_asset[transformed_item_type] ||= { type: transformed_item_type, data: {} }
          # Transform the item data fields and populate processed_items
          transform_item_type_data_fields(transformed_item_type, item_data, item_type_hierarchical_path, transformed_asset)
        end.compact

        transformed_asset.values
      end

      # Combines both `determine_source_item_type_hierarchical_path` and `get_mapped_item_type_or_default` logic
      def get_transformed_item_type(item_type, payload_type)
        item_type_hierarchical_path = case item_type
                                      when 'CLOUD'
                                        CLOUD
                                      when 'VIRTUAL_MACHINE'
                                        CLOUD_VIRTUAL_MACHINE
                                      when 'HOST'
                                        CLOUD_HOST
                                      when 'NODE'
                                        CLOUD_NODE
                                      when 'GCP', 'AWS', 'AZURE', 'VMWARE_VCENTER'
                                        "CLOUD>#{payload_type}>#{item_type}"
        end

        # Get mapped item type or default
        transformed_item_type = COMPUTE_HIERARCHY_ASSET_TYPE_MAPPING.fetch(item_type_hierarchical_path, item_type)
        [item_type_hierarchical_path, transformed_item_type.split('>').last]
      end

      # Transforms fields based on the hierarchical field transformation hash
      def transform_item_type_data_fields(transformed_item_type, item_data, source_item_type_hierarchical_path, transformed_asset)
        item_type_fields_transformation_mapping = get_mapped_item_type_fields_transformation(source_item_type_hierarchical_path)

        # If no mapping exists, return the original data without transforming keys
        return transformed_asset[transformed_item_type].merge!({ data: item_data })  unless item_type_fields_transformation_mapping
        item_data.each do |field, value| # Look up the mapping for the current field
          target_fields_info  = item_type_fields_transformation_mapping.dig(field.to_s)
          if target_fields_info
            target_item_type = target_fields_info[:target_asset_type].split('>').last
            target_item_field = target_fields_info[:target_asset_field]
            # Initialize target_item in processed_items if needed
            transformed_asset[target_item_type] ||= { type: target_item_type, data: {} }

            # Add value to the corresponding target_item_type and target_item_field
            transformed_asset[target_item_type][:data][target_item_field.to_sym] = value
          else
            # No mapping found, retain original field in transformed_item
            transformed_asset[transformed_item_type][:data][field.to_sym] = value
          end
        end
        transformed_asset
      end

      # Helper method to retrieve mappings at a hierarchical path
      def get_mapped_item_type_fields_transformation(source_item_type_hierarchical_path)
        return COMPUTE_HIERARCHY_ASSET_TYPE_FIELD_TRANSFORMATION[source_item_type_hierarchical_path]
      end
    end
  end
end
