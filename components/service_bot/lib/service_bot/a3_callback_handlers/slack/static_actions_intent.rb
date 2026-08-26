# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class StaticActionsIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          DM: ServiceBot::A3CallbackHandlers::Slack::StaticActionsIntent::Dm,
          GROUP: ServiceBot::FreddyCallbackHandlers::Slack::StaticActions::Group::Default
        }.with_indifferent_access.freeze

        def call
          HANDLER[scope].new(params: @params).call
        end
      end
    end
  end
end
