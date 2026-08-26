# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module Meta
        class LookupMeta
          attr_reader :lookup_info

          def initialize(params, evaluate_on)
            @lookup_info = {}
            params.each do |key, value|
              @lookup_info[key] =  LookupInfo.new(value, evaluate_on)
            end
          end
        end

        class LookupInfo
          attr_reader :name, :value
          def initialize(params, evaluate_on)
            @name = params[:name]
            @value = get_value(params[:value], evaluate_on)
          end

          def get_value(value, evaluate_on)
            if evaluate_on.is_a?(Itil::ItTask)
              evaluate_on.taskable.field_value(value, :id)
            else
              evaluate_on.field_value(value, :id)
            end
          end
        end
      end
    end
  end
end
