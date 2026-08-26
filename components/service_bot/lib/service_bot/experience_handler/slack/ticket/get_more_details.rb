# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Slack
      module Ticket
        class GetMoreDetails < ServiceBot::ExperienceHandler::Slack::OpenTicketOtherDetailsModal
          include ServiceBot::ExperienceHandler::Slack::TicketFinder
          def initialize(params:)
            super
          end

          private

          def ticket_info
            unless user_access_check
              view_name = :incident_collab_ticket_agent_show
            else
              view_name = :incident_collab_ticket_requester_show
            end
            @_incident_info ||= ::Ticket::TicketBlueprint.render_as_hash(ticket, view: view_name)
          end

          def ticket_fields
            unless user_access_check
              super
            else
             ticket_info[:view_all_fields]
            end
          end
        end
      end
    end
  end
end
