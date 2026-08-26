# frozen_string_literal: true
module StrongParams
  module Group
    private

    def accessible_permit_keys
      GroupConstants::FIELDS |
      [:email_on_assign, :assign_time, :import_id, :api_name, :type, :ticket_assign_type, :business_calendar_id, :observer_notification,
       :ocs_schedule_id, :business_function, :workspace_id, :agent_ids,
       agent_groups_attributes: [:group_id, :user_id, :observer, :privileges, :leader, :workspace_id], approval_module_mappings_attributes: [:actionable_method, :approval_status]]
    end

    def permit_cname
      :group
    end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end
  end
end
