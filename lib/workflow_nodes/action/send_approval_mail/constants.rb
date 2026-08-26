# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module Constants
        PERMITTED_VALUE_KEYS = %w[lookup_data user_data readers sr_lookup_fields const_users cab_agents loop_data]
        PERMITTED_META_KEYS = %w[lookup_data readers sr_lookup_fields cab_data loop_data]
      end
    end
  end
end
