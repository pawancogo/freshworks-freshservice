# frozen_string_literal: true
module UserDepartmentHelper
  def department_ids_from_names(department_names)
    department_ids = []
    return department_ids if department_names.blank?
    department_names.each do |department_name|
      # need to encode < > only other special char need to store as it is ie, &, ", '
      department = current_account.departments.where('name = ?', "#{ department_name.gsub(/[<>]/, CGI::Util::TABLE_FOR_ESCAPE_HTML__)}").first
      if department.nil?
        department = current_account.departments.new({ name: department_name })
        department.import = true
        department.save
      end
      department_ids << department.id if department.id
    end
    return department_ids
  end

  def get_department_ids(department_names)
    department_ids = department_ids_from_names(department_names)
    return department_ids if department_ids.present?
  end
end
