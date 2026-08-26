# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Slack
      class OpenSrOtherDetailsModal < ServiceBot::ExperienceHandler::Slack::OpenTicketOtherDetailsModal
        include ServiceBot::ExperienceHandler::Slack::ServiceRequestFinder
        def initialize(params:)
          super
        end

        private

        def ticket_info
          unless user_access_check
            view_name = :service_bot_collab_ticket_agent_show
          else
            view_name = :service_bot_collab_ticket_requester_show
          end
          @_service_request_info ||= ::Ticket::TicketBlueprint.render_as_hash(ticket, view: view_name)
        end

        def custom_fields
          ticket_info[:requested_catalog_item][:custom_fields].to_a
        end
      end
    end
  end
end
