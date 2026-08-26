# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Slack
      module ServiceRequestFinder
        include ServiceBot::ExperienceHandler::Slack::ModalStateHelper
        include ArchivalConcern

        private

        def ticket
          @_service_request ||= ( Account.current.service_requests.find_by(display_id: display_id) || fetch_archived_entity(display_id, true))
        end

        def display_id
          preserved_context['ticket_id']
        end
      end
    end
  end
end
