class Sandbox::Decorator::ItilDepartmentTemplate

  include Sandbox::Decorator
  include Sandbox::Constants

  def decorate_data(diff)
    diff[ITIL_DEPARTMENT_SYMBOL].each do |operation, file_data|
      next if operation.eql?(OPERATION_DELETED)
      diff[ITIL_DEPARTMENT_SYMBOL][operation].each do |file_name, value|
        handle_department_users(value) if value[ITIL_DEPARTMENT_USERS_SYMBOL].present?
        handle_department_field_data(value) if value[:department_form_field_data].present?
        diff[ITIL_DEPARTMENT_SYMBOL][operation].delete(file_name) if value.blank?
      end
      diff[ITIL_DEPARTMENT_SYMBOL].delete(operation) if diff[ITIL_DEPARTMENT_SYMBOL][operation].blank?
    end
    diff.delete(ITIL_DEPARTMENT_SYMBOL) if diff[ITIL_DEPARTMENT_SYMBOL].blank?
  end

  private

  def handle_department_users(department_data)
    department_user_data = department_data.delete(ITIL_DEPARTMENT_USERS_SYMBOL)
    decorated_user_data = {}
    department_user_data.each do |operation, file_data|
      decorated_user_data[operation] ||= []
      file_data.each do |file_name, value|
        decorated_user_data[operation] << value[:user_id]
      end
    end
    department_data[:members] = decorated_user_data
  end

  def handle_department_field_data(department_data)
    # collect field data key and destroy from department key.
    department_form_field_data = department_data.delete(:department_form_field_data)

    # change field names as labels using map.
    column_name_to_label_map = get_column_name_to_label_map

    department_form_field_data.each do |operation,field_data|
      field_data.each do |file_name, field_details|
        field_details.each do |column_name, value|
          field = column_name_to_label_map[column_name.to_s] 
          department_data[field.label] = value if field && !is_checkbox_from_null_to_false?(field,value) 
        end
      end
    end
  end

  def get_column_name_to_label_map
    return @column_to_label_map if defined?(@column_to_label_map)
    department_form = Account.current.department_form_from_cache
    @column_to_label_map = department_form.fields.each_with_object({}) { |field,hash| hash[field.column_name] = field }
  end

  def is_checkbox_from_null_to_false?(field,data)
    return true if field.type.eql?(CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_checkbox][:type]) && data.eql?([nil,false])
    false
  end

end