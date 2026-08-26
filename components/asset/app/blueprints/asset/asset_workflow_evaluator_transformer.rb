# frozen_string_literal: true

module Asset
  class AssetWorkflowEvaluatorTransformer < Blueprinter::Transformer
    include Itil::BusinessObject::BoConstants

    def transform(result_hash, object, options = {})
      # Build placeholder attributes
      placeholder_attributes = build_placeholder_attributes(object)
      # Add custom fields (using symbol key for consistency)
      placeholder_attributes[:custom_fields] = object.levelfield_values.to_json
      # Add source account ID if available (using symbol key for consistency)
      if object.respond_to?(:get_source_account_id) &&
         object.get_source_account_id.present? &&
         Account.current.itam_deprecated_cloud_actions?
        placeholder_attributes[:source_account_id] = object.get_source_account_id
      end
      # Only merge the placeholder attributes, not the entire object.attributes
      # The blueprint already includes the basic fields, we just need to add the computed ones
      result_hash.merge!(placeholder_attributes)
    end

    private

    # Builds placeholder attributes for a config item
    # @param config_item [Object] The config item object
    # @return [Hash] The placeholder attributes hash
    def build_placeholder_attributes(config_item)
      ASSET_PLACEHOLDER_FEILDS.each_with_object({}) do |(placeholder_key, method_name), attributes|
        attributes[placeholder_key.to_s] = config_item.safe_send(method_name)
      end
    end
  end
end
