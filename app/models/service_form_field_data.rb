class ServiceFormFieldData < ApplicationRecord

	belongs_to_account
	# belongs_to :employee_onboarding, :class_name =>'EmployeeOnboarding', :foreign_key =>'employee_onboarding_id'

end
