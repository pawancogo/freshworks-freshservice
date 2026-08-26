# frozen_string_literal: true

# TODO_TPCR: need to decide whether this should be part of the form_service or
# should it be part of the itil module as it is not part of the form_service
module FormService
  module FieldChoices
    class StatusChoiceTemplate < FormService::FieldChoices::Template
      def initialize(sla_timer:, **args)
        super(**args)
        @sla_timer = sla_timer
      end

      def choice_options
        super.merge(
          sla_timer: @sla_timer
        )
      end
    end
  end
end
