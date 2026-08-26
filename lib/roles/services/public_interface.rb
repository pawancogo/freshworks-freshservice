# frozen_string_literal: true
module Roles
  module Services
    class PublicInterface
      def admin_and_data_roles_name_by_id(current_account: Account.current)
        current_account.roles.where.not(role_type: Role::ROLE_TYPES[:admin_and_data]).pluck(:id, :name).to_h
      end
    end
  end
end
