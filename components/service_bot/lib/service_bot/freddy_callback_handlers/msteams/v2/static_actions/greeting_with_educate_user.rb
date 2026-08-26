# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module V2
        module StaticActions
          class GreetingWithEducateUser
            include ServiceBot::Message::Scope

            HANDLER = {
              DM: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser::Dm,
              GROUP: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::GreetingWithEducateUser::Group
            }.with_indifferent_access

            def initialize(params:)
              @params = params
            end

            def call
              HANDLER[scope].new(params: @params).call
            end
          end
        end
      end
    end
  end
end
