# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module Meta
        class LoopMeta
          attr_reader :loop_info
          def initialize(params)
            @loop_info = {}
            params.each do |key, value|
              @loop_info[key] = {}
              value.each do |c_key, c_value|
                @loop_info[key][c_key] = LoopInfo.new(c_value)
              end
            end
          end
        end
      end
    end
  end
end
