module DepartmentFieldsTestHelper

  def department_fields_index_pattern(department_fields)
     department_field_list = []
        department_fields.each do |department_field|
            department_field_list << department_field_pattern(department_field)[:department_field]
        end
        {
            department_fields: department_field_list
        }
  end

  def department_field_pattern(department_field)
    {
            department_field: {
                name: department_field.name.starts_with?('cf_') ? department_field.name[3..-1] : department_field.name,
                label: department_field.label,
                mandatory: department_field.required,
                is_default_field: department_field.default,
                created_at: department_field.created_at,
                updated_at: department_field.updated_at
            }
        }
  end

end