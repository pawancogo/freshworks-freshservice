# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketScheduleWorkflowConfiguration < InstanceManagement::Modules::TicketEventWorkflowConfiguration

      def workflow_type
        :schedule
      end
    end
  end
end
