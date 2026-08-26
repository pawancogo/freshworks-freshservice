# frozen_string_literal: true
module Sandbox
  module Transformer
    class BusinessCalendarPolicyTransformer
      include Sandbox::Constants
      include Sandbox::Helper::FilterCompTransformHelper

      def transform_pre_creation_data(model_data)
        transform_condition_data(model_data)
      end

      def transform_diff_calculation_data(model_data)
        transform_condition_data(model_data)
      end

      def transform_data(hash_data, import_mapper_info)
        # we need to convert module_type sym to integer as we're storing integer in db but enum gives us sym.
        hash_data[:module_type] = BusinessCalendarPolicy::MODULE_TYPES[hash_data[:module_type].to_sym] if hash_data[:module_type].present?
        return hash_data if hash_data.dig(:data, :conditions).blank?
        @import_mapper_info = import_mapper_info
        hash_data = transform_condition_data(hash_data)
        business_calendar_id = hash_data[:business_calendar_id]
        hash_data[:business_calendar_id] = import_mapper_info[Sandbox::ModelConstants::BUSINESSCALENDAR_MODEL.to_sym].try(:[], business_calendar_id).presence || business_calendar_id if business_calendar_id
        hash_data[:data] = hash_data[:data].to_json
        hash_data
      end

      private

      def transform_condition_data(model_data)
        model_data.deep_symbolize_keys!
        return model_data unless cond_v2?(model_data[:data][:conditions])
        model_data[:data][:conditions] = filter_comp_transform_data(model_data[:data][:conditions])
        model_data
      end
    end
  end
end
