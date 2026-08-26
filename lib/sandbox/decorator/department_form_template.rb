class Sandbox::Decorator::DepartmentFormTemplate

  include Sandbox::Constants
  include Sandbox::Formserv::Utils

  def decorate_data(diff)
    diff[DEPARTMENT_FORM_SYMBOL].each do |operation, file_data|
      file_data.each do |file_name,value|
        next if value.values.include?(nil)
        prod_fields = value[:prod_data].delete(:fields)
        sandbox_fields = value[:sandbox_data].delete(:fields)
        ancestor_fields = value[:ancestor_data].delete(:fields)
        
        filter_field_keys(prod_fields, DEPARTMENT_FORM_SYMBOL)
        filter_field_keys(sandbox_fields, DEPARTMENT_FORM_SYMBOL)
        filter_field_keys(ancestor_fields, DEPARTMENT_FORM_SYMBOL)

        decorated_data = compare_fields(prod_fields, sandbox_fields, ancestor_fields)
        diff[DEPARTMENT_FORM_SYMBOL][operation][file_name] = decorated_data
      end
    end
  end

end