# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module Meta
        class LoopInfo
          attr_reader :id, :node_id, :value, :name, :parent
          def initialize(params)
            @id = params[:id]
            @node_id = params[:node_id]
            @value = params[:value]
            @name = params[:name]
            @parent = params[:parent]
          end
        end
      end
    end
  end
end
