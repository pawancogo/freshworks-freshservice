# frozen_string_literal: true
module Support
  module Tickets
    module ShareTicketMethods
      private

      def share_with_department_users?
        (User.current.customer? && Account.current.msp_enabled?) || Account.current.ticket_sharing_department_search?
      end

      def validate_share_users_department(sharer_ids)
        department_ids = fetch_departments
        render_add_people_error(:current_user_not_part_of_any_department) and return if department_ids.blank?
        department_user_ids = fetch_department_users(sharer_ids, department_ids)
        render_add_people_error(:shared_users_not_part_of_current_user_departments) if department_user_ids.length != sharer_ids.length
      end

      def fetch_departments
        User.current.department_ids
      end

      def fetch_department_users(sharer_ids, department_ids)
        Account.current.department_users.where(department_id: department_ids, user_id: sharer_ids).group(:user_id).count.keys
      end
    end
  end
end
