# frozen_string_literal: true
module StrongParams::Itil
  def custom_fields_permit_keys
    custom_fields.each_with_object([]) do |field, result|
      result << multiselect_field_permit_keys(field) and next if field.all_multi_select_field?
      result << [field.field_name, "#{field.field_name}_date", "#{field.field_name}_time"] and next if field.field_type.eql?('custom_date')
      result << field.name
      field.nested_fields.each { |nf| result << nf.name } if field.nested_field?
    end
  end

  def itil_body_permit_keys
    body_attributes = [:description, :description_html]
    body_attributes |= [:id] if action_name.eql?('update')
    ["#{parent_module_name}_body_attributes": body_attributes]
  end

  def cmdb_requests_attributes_permit_keys
    params[permit_cname].dig(:cmdb_requests_attributes, :item_ids).kind_of?(Array) ? [item_ids: []] : [:item_ids]
  end

  def custom_fields
    current_account.safe_send("#{parent_module_name}_fields_from_cache").reject { |rf| rf.is_default_field? }
  end

  def multiselect_field_permit_keys(field)
    return { field.name => [] } if params[permit_cname].dig('custom_field_attributes', field.name).kind_of?(Array)
    field.name
  end
end
