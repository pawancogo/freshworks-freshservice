# frozen_string_literal: true
module Asset
  class DepartmentHandler
    include Cmdb::CmdbHelper

    def initialize
      @current_account = Account.current
    end

    def find_department_by_name(dept_name)
      dept_name = RailsFullSanitizer.sanitize(dept_name)
      return nil if dept_name.blank?
      @current_account.departments.find_by(name: dept_name)
    end

    def department_user_mapping_exists?(department_id, user_id)
      return true if @current_account.department_users.exists?(department_id: department_id, user_id: user_id)
      Rails.logger.info("Department - user mapping does not exist between department_id: #{department_id} and user_id: #{user_id} for account: #{@current_account.id}. So department will not be set.")
      false
    end
  end
end
