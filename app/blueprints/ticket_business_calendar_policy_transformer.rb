# frozen_string_literal: true

class TicketBusinessCalendarPolicyTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BaseConditionTransformationConcern

  def transform(result_hash, object, options = {})
    transform_conditions(result_hash, object)
    return result_hash, dependency_hash
  end

  def transform_conditions(result_hash, object)
    condition_data = object.data.dig('conditions')
    return result_hash if condition_data.blank?
    condition_data.deep_symbolize_keys!.each do |_key, conditions|
      conditions.each do |condition|
        transform_custom_field_value(condition)
        transform_custom_field_name(condition)
        transform_custom_object_data_source(condition)
      end
    end
    result_hash[:data]['conditions'] = condition_data
    result_hash
  end

  def field_module_type
    :TicketFieldConfiguration
  end

  def field_choice_module_type
    :TicketPicklistConfiguration
  end
end
