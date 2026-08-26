# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module V2
        module StaticActions
          class ShowMyTickets
            include ServiceBot::Message::Scope
            HANDLER = {
              DM: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyTickets::Dm,
              GROUP: ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyTickets::Group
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
