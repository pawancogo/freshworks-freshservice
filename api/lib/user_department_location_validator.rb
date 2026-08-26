# frozen_string_literal: true
module UserDepartmentLocationValidator
  def validate_depart_location_visibility(params = {})
    errors = Hash.new
    validate_department_location(params,  errors)
    if errors[:message].blank? && params[cname].key?(:department_ids) && params[cname].key?(:department_names)
      errors[:message] = :department_ids_names_not_allowed
    elsif errors[:message].blank? && params.key?(:location_id) && params.key?(:location_name)
      errors[:message] = :location_id_name_not_allowed
    end
    return errors
  end

  def validate_department_location(params, errors)
    errors[:message] = :department_ids_names_location_id_not_allowed if params.key?(:department_names) && params.key?(:department_ids) && params.key?(:location_id) && params.key?(:location_name)
  end
end
