# frozen_string_literal: true
module StrongParams
  module Role
    private

    def accessible_permit_keys
      [:name, :description, :privilege_list, :default, :role_type, :api_name, :role, :privileges, modules_scope: {}]
    end

    def accessible_except_keys
      [:user_count]
    end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end
  end
end
