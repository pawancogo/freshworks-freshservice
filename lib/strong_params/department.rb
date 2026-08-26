# frozen_string_literal: true
module StrongParams
  module Department
    private

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      [:name, :description, :domain_names, :api_name, custom_field: {}, department_users_attributes: {}]
    end
  end
end
