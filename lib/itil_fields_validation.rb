# frozen_string_literal: true

module ItilFieldsValidation
  private

  def mandatory_fields_validation_for_closure
    fields_required_for_closure.each do |field|
      value = field_value(field)
      return false if value.blank?
      return false unless validate_nested_picklist(field, value) if nested_picklist_field?(field)
    end
    true
  end

  def nested_picklist_field?(field)
    Itil::CustomFormField::ALL_NESTED_FIELDS.include?(field.field_type)
  end

  def validate_nested_picklist(field, value)
    picklist_values = get_picklist_values(field)
    picklist_value = detect_picklist_value(picklist_values, value)
    return false unless picklist_value
    sub_picklist_values = picklist_value.sub_picklist_values
    return true if sub_picklist_values.blank?
    field.nested_fields.sort_by(&:level).each do |nested_field|
      value = field_value(nested_field)
      return false if value.blank?
      break if nested_field.level > 2
      picklist_value = detect_picklist_value(sub_picklist_values, value)
      next unless picklist_value
      sub_picklist_values = picklist_value.sub_picklist_values
      break if sub_picklist_values.blank?
    end
    true
  end

  def detect_picklist_value(picklist_values, value)
    picklist_values.detect { |picklist| picklist.value.eql?(value) }
  end

  def field_value(field)
    if field.is_default_field?
      field_name = 'agent'.eql?(field.name) ? :owner : field.name.to_sym
      return @item.send(field_name)
    else
      cf_hash = @item.custom_field_hash_v2.find { |hash| hash[:name] == field.name }
      value = cf_hash[:value]
      ((field.field_type == 'custom_checkbox') && (value == false)) ? nil : value
    end
  end

  def fields_required_for_closure
    @item.workspace.send("all_#{cname}_fields_from_cache").select { |field| field.respond_to?(:required_for_closure) && field.required_for_closure }
  end
end
