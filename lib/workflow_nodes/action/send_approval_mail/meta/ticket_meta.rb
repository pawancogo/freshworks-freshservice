# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      module Meta
        class TicketMeta
          attr_reader :readers, :lookup_data, :sr_lookup_fields, :loop_data

          def initialize(params, evaluate_on)
            @readers = ReaderMeta.new(params[:readers])
            @loop_data = LoopMeta.new(params[:loop_data])
            @lookup_data = LookupMeta.new(params[:lookup_data], evaluate_on)
            @sr_lookup_fields = SrLookupMeta.new(params[:sr_lookup_fields], evaluate_on)
          end
        end
      end
    end
  end
end
