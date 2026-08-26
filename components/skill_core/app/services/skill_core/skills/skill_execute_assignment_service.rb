# frozen_string_literal: true

module SkillCore
  module Skills
    class SkillExecuteAssignmentService < ApplicationService
      attr_accessor :ticket, :options

      def initialize(ticket:, options: {})
        @ticket = ticket
        @options = options
      end

      def call
        return if ticket.skill_id.present?
        freddy_response = fetch_ticket_skill
        return unless freddy_response.success?
        assign_skill_to_ticket(freddy_response.body)
        freddy_response
      end

      private

      def fetch_ticket_skill
        FetchTicketSkillService.new(ticket: ticket, options: options).call
      end

      def assign_skill_to_ticket(response)
        response['ticket_id'] = ticket.id
        skill_service = Karafka::SkillCore::SetTicketSkillService.new(event: 'skill_create', payload: response)
        skill_service.call
      end
    end
  end
end
