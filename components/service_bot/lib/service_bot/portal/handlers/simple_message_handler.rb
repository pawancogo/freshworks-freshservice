# frozen_string_literal: true

module ServiceBot
  module Portal
    module Handlers
      class SimpleMessageHandler < ServiceBot::Portal::Handlers::BaseIntentHandler
        private

        def content_type
          "message"
        end
      end
    end
  end
end
