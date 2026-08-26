class Sandbox::Validation::DepartmentformHandler
	include Sandbox::Constants
	include Sandbox::Utils
	include Sandbox::Formserv::Utils

	def perform_validation(model_data)
		@validation_message = {}
		if model_data[OPERATION_MODIFIED].present?
			validate_uniqueness(model_data[OPERATION_MODIFIED])
			validate_limit(model_data[OPERATION_MODIFIED])
		end
		@validation_message
	end

	private

	def validate_limit(data)
		objects = get_department_forms(data)
		objects.each do |object|
			diff_details = data[:"#{object.id}.txt"]
			limit_exceeded_field_names = validate_field_limit(diff_details, DEPARTMENT_FORM_MODEL)
			if limit_exceeded_field_names.present?
				@validation_error ||= true
				add_to_validation_message(object, :count_error, limit_exceeded_field_names)
			end
		end
	end

	def validate_uniqueness(data)
		objects = get_department_forms(data)
		objects.each do |object|
			diff_details = data[:"#{object.id}.txt"]
			uniqueness_mismatches = validate_field_uniqueness(diff_details)
			add_to_validation_message(object,:uniq_error, uniqueness_mismatches) if uniqueness_mismatches.present?
		end
	end

	def scoper
		Account.current.department_forms
	end

	def get_department_forms(model_data)
		obj_ids = model_data.keys.map { |file_name| get_id_from_file(file_name.to_s) }
		scoper.where(id: obj_ids)
	end

	def add_to_validation_message(object, error_type, error_info)
		department_form = DEPARTMENT_FORM_MODEL.underscore.to_sym
		@validation_message[department_form] ||= {}
		@validation_message[department_form][DEPARTMENT_FIELDS] ||= {}
		@validation_message[department_form][DEPARTMENT_FIELDS].merge!({
			error_type.to_sym => error_info
		})
	end

end
