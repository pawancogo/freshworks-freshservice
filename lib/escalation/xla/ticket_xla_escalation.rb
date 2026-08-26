# frozen_string_literal: true

module Escalation
  module Xla
    # Ticket XLA breach orchestration: {#scoper}, {#module_type}, and {#policy_type} from {::Ticket::XlaPolicyConfig}.
    class TicketXlaEscalation < Base
      def escalation_notification_type
        ::EmailNotification::TICKET_XLA_SCORE_BREACHED
      end

      def scoper
        ::Helpdesk::Ticket
      end

      def module_type
        :ticket
      end

      def policy_type
        :xla_policy
      end
    end
  end
end
