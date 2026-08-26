# frozen_string_literal: true
module CustomFieldsHelper
  def module_fields_count(custom_fields, module_name, section_field_count = nil)
    ws_name = Workspace.current.global_workspace? ? "GLOBAL" : "LOCAL"
    field_types = "#{module_name}Constants::#{ws_name}_WORKSPACE_FIELDS_LIMIT".constantize
    field_data_group = custom_fields.group_by { |field| field.field_type }.symbolize_keys
    hsh = {}
    field_types.each do |key, value|
      if !key.eql?(:section)
        if hsh[key].nil?
          total_val = field_data_group[key].length
          value[:similar_fields].each do |f|
            total_val += field_data_group[f].length
          end
          hsh[key] = (Account.current.non_flexi_tf_special_limit? && value[:special_limit].present? ? value[:special_limit] : value[:limit]) - total_val
          value[:similar_fields].each{ |f| hsh[f] = hsh[key] }
        end
      else
        hsh[:section] = field_types[:section][:limit] - section_field_count
      end
    end
    hsh
  end
end
