# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module Meta
        class ChangeMeta
          attr_reader :readers, :lookup_data, :cab_data, :loop_data

          def initialize(params, evaluate_on)
            @readers = ReaderMeta.new(params[:readers])
            @loop_data = LoopMeta.new(params[:loop_data])
            @lookup_data = LookupMeta.new(params[:lookup_data], evaluate_on)
            @cab_data = Account.current.agent_groups.where(group_id: params[:cab_data]).pluck(:user_id)
          end
        end
      end
    end
  end
end
