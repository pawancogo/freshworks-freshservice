# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      class TicketApprovalValue
        attr_reader :approval_value

        def initialize(values)
          @approval_value = values.map { |v| parse_change_value(v) }
        end

        private

        def parse_change_value(value_hash)
          case value_hash[:type]
          when "readers", "user_data", "const_users", "sr_lookup_fields", "lookup_data", "loop_data"
            ApprovalValue.new(value_hash)
          else
            raise "Unknown type: #{value_hash[:type]}"
          end
        end
      end
      class ApprovalValue
        attr_reader :value, :type

        def initialize(params)
          @value = params[:value]
          @type = params[:type]
        end
      end
    end
  end
end
