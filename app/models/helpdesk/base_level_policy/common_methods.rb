# frozen_string_literal: true
module Helpdesk::BaseLevelPolicy::CommonMethods
  include LookupFields::HandlerMethods

  def handle_dropdown_field_transformation(key, value, evaluate_on)
    field = fetch_field_by_column_name(key, evaluate_on)
    if field.multi_lookup_field? || field.lookup_field?
      # used with_indifferent_access here, since field options keys present in ticket and change are of different types.
      value.each_with_object([]) { |val, res_array| res_array << transform_lookup_field(field.field_options.with_indifferent_access.dig('data_source'), val, field) }
    else
      value.each_with_object([]) { |val, res_array| res_array << safe_send("transform_multi_select_#{evaluate_on}_field", val) }
    end
  end

  def transform_lookup_field(datasource, values, field)
    return nil if values.blank?
    if LookupFields::Constants::DATA_SOURCES_BY_TOKEN.value?(datasource.to_i)
      datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[datasource.to_i]
      return fetch_options_list(datasource, values).pluck(:name)
    else
      bo_field_values = bo_source_values(field.bo_id, values)
      bo_field_values.is_a?(Array) ? bo_field_values.collect { |bo_field_value| bo_field_value[1] } : bo_field_values
    end
  end

  def transform_multi_select_ticket_field(value)
    Helpdesk::PicklistValue.values_by_display_ids(value).pluck(:value)
  end

  def transform_multi_select_change_field(multi_select_val)
    return nil if multi_select_val.blank?
    Itil::PicklistValue::values_by_display_ids(multi_select_val).pluck(:value)
  end

  def fetch_field_by_column_name(key, evaluate_on)
    module_specific_fields(evaluate_on).detect { |x| x.safe_send(referenced_column_name(key)) == key.to_s }
  end

  def module_specific_fields(evaluate_on)
    @parent_entity_fields ||= Account.current.safe_send("#{evaluate_on}_fields_from_cache")
  end

  def referenced_column_name(key)
    case key.to_s
    when /#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}/, /#{Itil::ChangeField::MSCF_COL_PREFIX}/, /#{Itil::ChangeField::LF_VIR_COL_PREFIX}/
      :prefered_ff_col
    else
      :name
    end
  end
end
