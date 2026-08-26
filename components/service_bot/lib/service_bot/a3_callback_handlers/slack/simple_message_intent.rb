# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class SimpleMessageIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          DM: ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent::Dm,
          GROUP: ServiceBot::A3CallbackHandlers::Slack::SimpleMessageIntent::Group
        }.with_indifferent_access.freeze

        def call
          HANDLER[scope].new(params: @params).call
        end
      end
    end
  end
end
