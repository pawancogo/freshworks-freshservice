# frozen_string_literal: true

module Escalation
  module EscalationTriggerResolver
    MODULE_TYPE_TICKET = :ticket
    POLICY_TYPE_XLA = :xla_policy

    ESCALATION_CLASSES_BY_PAIR = {
      [MODULE_TYPE_TICKET, POLICY_TYPE_XLA] => ::Escalation::Xla::TicketXlaEscalation
    }.freeze

    class << self
      # +module_type+ and +policy_type+ are symbols (same contract as enqueue: see PolicyConcerns::Xla, Trigger).
      def resolve(module_type, policy_type)
        return if module_type.blank? || policy_type.blank?

        ESCALATION_CLASSES_BY_PAIR[[module_type.to_sym, policy_type.to_sym]]
      end
    end
  end
end
