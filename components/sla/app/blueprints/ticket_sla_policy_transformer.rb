# frozen_string_literal: true
class TicketSlaPolicyTransformer < InstanceManagementTransformer
  include ::InstanceManagement::BaseConditionTransformationConcern

  def field_module_type
    :TicketFieldConfiguration
  end

  def field_choice_module_type
    :TicketPicklistConfiguration
  end

  def transform_conditions(result_hash, object)
    return result_hash if object.conditions.blank?
    return super if old_sla_cond_format?(object.conditions)
    transformed_conditions = {}

    result_hash[:conditions].each do |key, cond_val|
      if cond_val.is_a?(Hash)
        transformed_conditions[key] = transform_sla_nested_cond(key, cond_val)
      else
        tmp_cond = {
          name: key,
          value: key.to_s.eql?('requested_parent_catalog_item') ? cond_val[:ids] : cond_val,
          evaluate_on: 'ticket'
        }
        transform_custom_field_value(tmp_cond)
        transformed_conditions[key] = key.to_s.eql?('requested_parent_catalog_item') ? { ids: tmp_cond[:value] }.with_indifferent_access : tmp_cond[:value]
      end
    end

    result_hash[:conditions] = transformed_conditions.with_indifferent_access
    result_hash
  end

  def old_sla_cond_format?(conditions)
    conditions.blank? || conditions.key?(:all) || conditions.key?(:any)
  end

  def transform_sla_nested_cond(key, cond_val)
    tmp_cond = {
      name: key,
      value: cond_val[:value],
      evaluate_on: 'ticket'
    }
    transformed_conditions = { value: tmp_cond[:value], nested_rules: [] }

    transform_custom_field_value(tmp_cond)

    cond_val[:nested_rules].each do |nested_rule|
      nested_rule[:evaluate_on] = 'ticket'
      transform_custom_field_value(nested_rule)
      nested_rule.delete(:evaluate_on)
      transformed_conditions[:nested_rules] << nested_rule.with_indifferent_access
    end
    transformed_conditions
  end
end
