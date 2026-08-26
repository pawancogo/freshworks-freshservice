# frozen_string_literal: true

module Freddy
  module Central
    module CopilotFeatureHandlers
      class Base
        def initialize(account:)
          @account = account
        end

        # Override in subclasses when :update should filter by request param keys (any key present => run).
        def self.param_keys
          []
        end

        def call(action:)
          raise NotImplementedError, "#{self.class.name} must implement #call"
        end

        protected

        attr_reader :account
      end
    end
  end
end
