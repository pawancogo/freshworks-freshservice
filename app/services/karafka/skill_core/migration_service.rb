# frozen_string_literal: true
module Karafka
  module SkillCore
    class MigrationService < SetTicketSkillService
      def assign_skill_to_ticket(ticket)
        skill_id = nil
        ActiveRecord::Base.transaction do
          skill_id = find_or_create_skill
          ticket.skill_id = skill_id
          ticket.schema_less_ticket.update_columns(text_tc04: ticket.schema_less_ticket.text_tc04)
        end

        # Enqueue central push to adhoc_backend_migration queue
        job_args = {
          ticket_id: ticket.id,
          skill_id: skill_id
        }

        SidekiqWorker.enqueue(Karafka::SkillCore::SkillMigrationWorker, job_args)
      rescue => e
        Rails.logger.error "Exception while assigning skill to ticket: #{ticket.id}, account_id: #{Account.current.id}, skill_id: #{skill_id}, message: #{e.message}"
        raise e
      end
    end
  end
end
