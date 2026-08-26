# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module V2
        module StaticActions
          class ShowMyClosedTickets
            include ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::StaticActionsHelper

            def initialize(params:)
              @params = params
            end

            def call
              ask_user_to_check_dm_in_channel
              User.current.agent? ? post_agent_options_to_channels : show_requester_tickets
            end

            private

            def post_agent_options_to_channels
              ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowAgentOptions.new(params: @params, status: :resolved).call
            end

            def show_requester_tickets
              ServiceBot::Msteams::MyTickets.new(params: @params, scope: :resolved_and_closed_tickets, status: :resolved).call
            end
          end
        end
      end
    end
  end
end
