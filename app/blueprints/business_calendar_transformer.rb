# frozen_string_literal: true

class BusinessCalendarTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BaseConditionTransformationConcern

  def transform(result_hash, object, options = {})
    transform_conditions(result_hash, object)
    result_hash
  end

  def transform_conditions(result_hash, object)
    condition_data = object.condition_data
    return result_hash if condition_data.blank?
    condition_data.deep_symbolize_keys!.each do |_key, conditions|
      conditions.each do |condition|
        transform_custom_field_value(condition)
        transform_custom_field_name(condition)
      end
    end
    result_hash[:condition_data] = condition_data
    result_hash
  end
end
