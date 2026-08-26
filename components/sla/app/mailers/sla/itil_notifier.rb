# frozen_string_literal: true
module Sla
  class ItilNotifier < ::SlaNotifier
    def self.process_notification(entity, agent, params)
      escalation(entity, agent, params).deliver_custom
    end
  end
end
