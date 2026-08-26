# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketSubflowConfiguration < InstanceManagement::Modules::TicketEventWorkflowConfiguration
      def workflow_type
        :subflow
      end
    end
  end
end
