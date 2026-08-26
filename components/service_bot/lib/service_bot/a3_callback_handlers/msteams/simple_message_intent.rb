# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class SimpleMessageIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        Handler = {
          DM: ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Dm,
          GROUP: ServiceBot::A3CallbackHandlers::Msteams::SimpleMessageIntent::Group
        }.with_indifferent_access.freeze

        def call
          Handler[scope].new(params: @params).call
        end
      end
    end
  end
end
