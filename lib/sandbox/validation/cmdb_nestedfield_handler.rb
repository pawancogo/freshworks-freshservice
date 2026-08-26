class Sandbox::Validation::CmdbNestedfieldHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def perform_validation(model_data)
    @validation_message = {}
    validate_creation(model_data[OPERATION_ADDED]) if model_data[OPERATION_ADDED].present?
  end

  private

  def validate_creation(data)
    data.each do |filename, changes|
      ci_type_id = @ci_type_map[get_parent_id_from_file(filename.to_s).to_s]
      add_to_validation_message(changes[:label], :limit_reached, I18n.t('custom_fields.limit_reached')) if @validate_ci_columns[ci_type_id].present? && @validate_ci_columns[ci_type_id]['text'].shift.nil?
    end
  end

  def add_to_validation_message(type_field_name, error_type, error_info)
    @validation_error ||= true
    @validation_message[:cmdb_nested_field] ||= {}
    @validation_message[:cmdb_nested_field][type_field_name] ||= {}
    @validation_message[:cmdb_nested_field][type_field_name].merge!({ error_type => error_info })
  end
end
