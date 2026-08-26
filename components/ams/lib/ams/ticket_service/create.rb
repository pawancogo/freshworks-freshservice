# frozen_string_literal: true

module Ams
  class TicketService
    class Create < Ams::TicketService::Base
      include Helper::DescriptionHelper

      def call
        create_ticket
      end

      private

      def create_ticket
        @ticket = build_ticket
        if @ticket.save_ticket && note_params.present?
          build_notes(reload_ticket, note_params)
          reload_ticket.save_ticket
        end
        @ticket
      end

      def build_ticket
        ticket = @current_account.tickets.new(ticket_params)
        handle_ticket_custom_fields(ticket)
        handle_workflow_actions(ticket)
      end

      def reload_ticket
        @reload_ticket ||= @current_account.tickets.find_by(id: @ticket.id)
      end

      def ticket_params
        super.tap do |hsh|
          hsh[:requester_id] = @params[:requester_id] || system_user_id
          hsh[:workspace_id] = @params[:workspace_id]
          hsh[:source] = TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]
          hsh[:ticket_body_attributes] = description
          hsh[:tag_names] = tag_params if tag_params.present?
          if major_incident?
            Current::MajorIncident.mim_event!
            hsh[:ticket_type] = TicketConstants::MAJOR_INCIDENT
          end
        end
      end

      def major_incident?
        @params[:ticket_type] == TICKET_TYPE[:major_incident] &&
          Account.current.features_included?(:major_incident)
      end

      def system_user_id
        @current_account.system_user_from_cache.id
      end

      def description
        # check for manual creation of ticket description
        desc = @params.key?(:actual_description) ? @params[:actual_description] : construct_description(@params[:description])
        {
          description_html: Helpdesk::HtmlSanitizer.clean(desc)
        }
      end
    end
  end
end
