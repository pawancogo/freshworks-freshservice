# frozen_string_literal: true

module Integration
  module Admin
    module CannedResponsesCrudHelpers
      # Named StandardError subclass for setup failures (Sonar S7815/S7794).
      class FixtureError < StandardError; end
    end
  end
end
