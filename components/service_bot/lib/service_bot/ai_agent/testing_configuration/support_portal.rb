# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module TestingConfiguration
      class SupportPortal < BaseTestingConfiguration
        protected

        def channel_type
          'support_portal'
        end
      end
    end
  end
end
