# frozen_string_literal: true
module Offboarding
  class SuccessorUpdateWorker < BaseWorker
    sidekiq_options queue: :relatedtickets

    def perform(args)
      begin
        @account = Account.current
        @account.offboarding_templates.where(parent_template_id: args[:template_id]).each do |template|
          template.template_data['status'] = ::Ticket::TicketField::TicketStatus::OPEN
          template.parent_template_id = nil
          template.save!
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error while updating successor tickets while deleting offboarding template : #{args[:template_id]} for account #{@account.id} Exception: #{e.class} Exception Message: #{e.message}")
      end
    end
  end
end
