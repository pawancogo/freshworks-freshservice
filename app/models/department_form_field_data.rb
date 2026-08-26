class DepartmentFormFieldData < ApplicationRecord

	include ::InstanceManagementConcerns::SandboxConcern
	belongs_to_account

  stores_field_data parent_id: 'department_id', parent_class: 'Itil::Department',
                    parent_name: 'department',
                    form_id: 'department_form_id', form_class: 'DepartmentForm',
                    form_name: 'department_form'
	before_save :set_custom_date_field_value
	after_commit :touch_department, on: [:update]

	handle_sandbox_operation parent_module: 'itil/department', parent_column: :department_id

	private

	def set_custom_date_field_value
		changes.keys.each do |column_name|
			send(:write_attribute, column_name.to_sym, safe_send(column_name).time) if column_name.starts_with?('cf_date') && safe_send(column_name).present?
		end
	end

	def touch_department
		department.update(updated_at: updated_at)
	end
end
