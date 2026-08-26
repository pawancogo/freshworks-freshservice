# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      class ChangeApprovalValue < SendApprovalMail::TicketApprovalValue
        def parse_change_value(value_hash)
          case value_hash[:type]
          when "readers", "user_data", "const_users", "cab_data", "cab_agents", "lookup_data", "loop_data"
            ApprovalValue.new(value_hash)
          else
            raise "Unknown type: #{value_hash[:type]}"
          end
        end
      end
    end
  end
end
