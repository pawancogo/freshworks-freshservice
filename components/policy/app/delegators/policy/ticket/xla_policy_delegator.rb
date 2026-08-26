# frozen_string_literal: true

module Policy
  module Ticket
    class XlaPolicyDelegator < ::Policy::PolicyDelegator
      # Phase 1: same validations as base (name uniqueness, policy limit).
      # Add XLA-specific validations here when needed.
    end
  end
end
