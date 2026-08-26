# frozen_string_literal: true
module Sandbox
  module Transformer
    class AssignmentPolicyTransformer
      include Sandbox::Constants
      include Sandbox::Helper::FilterCompTransformHelper

      def transform_pre_creation_data(model_data)
        transform_condition_data(model_data)
      end

      def transform_diff_calculation_data(model_data)
        transform_condition_data(model_data)
      end

      def transform_data(model_data, import_mapper_info)
        model_data[:module_type] = IntelligentAssignment::Public::Constants::MODULE_TYPE[model_data[:module_type].to_sym]
        return model_data if model_data.dig(:data, :conditions).blank?
        @import_mapper_info = import_mapper_info
        transform_condition_data(model_data)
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
