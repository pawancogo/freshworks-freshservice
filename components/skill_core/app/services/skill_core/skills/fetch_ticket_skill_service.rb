# frozen_string_literal: true

module SkillCore
  module Skills
    class FetchTicketSkillService < ApplicationService
      attr_accessor :ticket, :options

      def initialize(ticket:, options: {})
        @ticket = ticket
        @options = options
      end

      def call
        return if ticket.blank?
        fetch_ticket_skill
      end

      private

      def fetch_ticket_skill
        response = MlServiceProxy.new(url: request_url, request_method: :post, body: construct_request_body, additional_headers: additional_headers).call
        Rails.logger.info "Ticket Skill ML Response for ticket #{ticket.display_id} :: account #{Account.current.id} :: #{response.body}"
        response
      end

      def request_url
        "#{MlServiceConfig[:ml_base_path]}#{MlServiceConfig[:freddy_advice][:ticket_skill_suggestion_path]}"
      end

      def construct_request_body
        request_body = {
          id: ticket.id,
          subject: ticket.subject,
          description: ticket.description,
          ticket_type: ticket.ticket_type
        }
        request_body[:catalog_items] = fetch_catalog_items if ticket.service_request?
        request_body
      end

      def fetch_catalog_items
        ticket.catalog_items.map do |item|
          {
            id: item.id,
            name: item.name
          }
        end
      end

      def additional_headers
        {
          'account-id' => Account.current.id
        }
      end
    end
  end
end
