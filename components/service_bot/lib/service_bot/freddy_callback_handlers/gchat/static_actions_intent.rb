# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      class StaticActionsIntent
        include ServiceBot::Message::Scope
        def initialize(params:)
          @params = params
        end

        HANDLER = {
          DM: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Dm,
          GROUP: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group
        }.with_indifferent_access

        def call
          HANDLER[scope].new(params: @params).call
        end
      end
    end
  end
end
