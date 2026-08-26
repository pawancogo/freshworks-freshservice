# frozen_string_literal: true

module Integration
  # Raised when test-setup API calls (ticket/agent/group creation, etc.) fail.
  # Satisfies both SonarQube S7815 (explicit class) and S7794 (not RuntimeError).
  class SetupError < StandardError; end
end
