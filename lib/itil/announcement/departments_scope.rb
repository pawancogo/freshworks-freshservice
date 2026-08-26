# frozen_string_literal: true

module Itil
  class Announcement
    module DepartmentsScope
      def departments_scope
        return scoper.none if user_department_ids.blank?
        scoper.where(
          item_access_mappings: {
            accessible_type: Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:itil_department],
            accessible_id: user_department_ids
          }
        )
      end

      def user_department_ids
        @_user_department_ids ||= @user.department_users.pluck(:department_id)
      end
    end
  end
end
