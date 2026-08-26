# frozen_string_literal: true

module Ticket
  class MarkAsClosedWorker < BaseWorker

    sidekiq_options queue: :ticket_bulk_actions

    def perform(args)
      set_current_user(args)
      RequestStore.store[:ticket_bulk_closure] = true
      ticket_ids = args[:ticket_ids]
      items = Account.current.tickets.where(id: ticket_ids)
      status_id = args[:status_id]
      failed_ids = items.each_with_object([]) do |item, failure_arr|
        item.skip_closure_rules = true
        item.skip_eob_eof_status_update = args[:skip_eob_eof_status_update]
        item.skip_survey_notification = args[:disable_notification] if item.respond_to?(:skip_survey_notification=)
        failure_arr << item.id unless item.update(status: status_id)
      end
      RequestStore.store[:ticket_bulk_closure] = false
      success_ticket_ids = ticket_ids - failed_ids
      send_email_notificaiton(args, success_ticket_ids) if success_ticket_ids.present?
      log_failed_tickets(args, failed_ids) if failed_ids.present?
    end

    private

    # use ticket ids instead of display_ids for triggering email notifications
    def send_email_notificaiton(args, success_ticket_ids)
      SidekiqWorker.enqueue(Ticket::TicketBulkClosure, ticket_ids: success_ticket_ids,
        disable_notification: args[:disable_notification], action: args[:action].to_sym)
    end

    def log_failed_tickets(args, failed_ids)
      Rails.logger.info "Ticket :: #{args[:action]} failed :: Account: #{Account.current.id} Ticket ids: #{failed_ids}"
    end
  end
end
