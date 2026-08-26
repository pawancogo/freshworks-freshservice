# frozen_string_literal: true
module Seeds
  module Workspace
    class TicketTypes < Seeds::BaseFixture
      def seed
        begin
          ::Workspace::EnableTicketTypeChoices.new(current_workspace, Current.workspace_creation_seeding&.dig(:selected_request_type)).perform unless current_workspace.cloned_workspace?
        rescue => e
          Rails.logger.tagged("ESM-FIXTURE") { Rails.logger.info "Workspace Fixtures failed while seeding ticket type choice mapping #{e.message} and backtrace #{e.backtrace}" }
        end
      end
    end
  end
end
