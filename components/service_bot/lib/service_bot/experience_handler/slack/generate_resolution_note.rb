# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Slack
      class GenerateResolutionNote
        include ServiceBot::Message::Slack::AutoTicketCreationMethods

        def initialize(params)
          @params = params.with_indifferent_access
        end

        def call
          return unless should_generate_resolution_notes?
          ServiceBot::Freddy::ResolutionNotes.new(ticket: auto_ticket).call
        rescue => e
          Rails.logger.error("Failed to trigger resolution notes generation: #{e.message}, auto_ticket: #{auto_ticket&.id}, account_id: #{Account.current.id}")
        end

        private

        def should_generate_resolution_notes?
          va_auto_incident_creation_enabled? &&
          auto_ticket.present? &&
          Account.current.ticket_resolution_notes_enabled? &&
          Account.current.freddy_copilot_addon?
        end
      end
    end
  end
end
