# frozen_string_literal: true
module Karafka
  module SkillCore
    class SetTicketSkillService < SyncService
      def call
        Rails.logger.warn "[SkillRouting]: Invalid payload for account #{Account.current.id} - Payload: #{payload.inspect}" and return unless valid_payload?
        ticket = find_ticket(payload['ticket_id'])
        Rails.logger.warn "[SkillRouting]: Ticket not found for account #{Account.current.id} with ticket_id: #{payload['ticket_id']}" and return unless ticket

        assign_skill_to_ticket(ticket)
      end

      private

      def valid_payload?
        %w[ticket_id entities intent].all? { |key| payload[key].present? }
      end

      def find_ticket(ticket_id)
        Account.current.tickets.find_by(id: ticket_id)
      end

      def assign_skill_to_ticket(ticket)
        skill_id = nil
        ActiveRecord::Base.transaction do
          skill_id = find_or_create_skill
          ticket.update!(skill_id: skill_id)
        end
      rescue => e
        Rails.logger.error "Exception while assigning skill to ticket: #{ticket.id}, account_id: #{Account.current.id}, skill_id: #{skill_id}, message: #{e.message}"
        raise e
      end

      def find_or_create_skill
        entities_string = payload['entities'].map(&:strip).sort.join(', ')
        skill_id = Account.current.find_skill_by_intent_and_entities(payload['intent'], entities_string)
        return skill_id if skill_id

        Account.current.skills.create!(intent: payload['intent'], entities: entities_string, name: "#{payload['intent']} | #{entities_string}").id
      end
    end
  end
end
