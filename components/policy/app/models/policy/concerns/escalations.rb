# frozen_string_literal: true

module Policy
  module Concerns
    # Reusable concern for policy types that support escalations (e.g. XLA).
    # Include only in models that have escalation config (e.g. Policy::Ticket::XlaPolicy).
    module Escalations
      extend ActiveSupport::Concern

      included do
        has_one :escalation, class_name: 'Policy::Escalation', foreign_key: :policy_id, dependent: :destroy, autosave: true
      end

      # Escalation config from the escalations table (policy has one escalation). Not stored in policy_details.
      def escalations
        escalation&.escalation_config || {}
      end
    end
  end
end
