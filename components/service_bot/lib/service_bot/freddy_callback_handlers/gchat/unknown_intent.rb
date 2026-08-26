# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      class UnknownIntent
        include ServiceBot::Message::Scope

        def initialize(params:)
          @params = params
        end

        HANDLER = {
          DM: ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm,
          GROUP: ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group
        }.with_indifferent_access

        def call
          HANDLER[scope].new(params: @params).call
        end
      end
    end
  end
end
