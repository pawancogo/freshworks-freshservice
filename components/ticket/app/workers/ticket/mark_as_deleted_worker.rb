# frozen_string_literal: true

module Ticket
  class MarkAsDeletedWorker < BaseWorker

    sidekiq_options queue: :ticket_bulk_actions

    def perform(args)
      set_current_user(args)
      RequestStore.store[:ticket_bulk_closure] = true
      ticket_display_ids = args[:ticket_display_ids]
      ticket_ids = args[:ticket_ids]
      items = ticket_ids.present? ? Account.current.tickets.where(id: ticket_ids) : Account.current.tickets.where(display_id: ticket_display_ids)
      deleted = args[:deleted]
      success_ticket_ids = []
      failed_ids = items.each_with_object([]) do |item, failure_arr|
        item.skip_eob_eof_status_update = args[:skip_eob_eof_status_update]
        item.update(deleted: deleted) ? success_ticket_ids << item.id : failure_arr << item.display_id 
      end
      RequestStore.store[:ticket_bulk_closure] = false
      send_email_notificaiton(args, success_ticket_ids) if args[:action].eql?('delete_multiple') && success_ticket_ids.present?
      log_failed_tickets(args, failed_ids) if failed_ids.present?
    end

    private

    # use ticket ids instead of display_ids for triggering email notifications
    def send_email_notificaiton(args, success_ticket_ids)
      SidekiqWorker.enqueue(Ticket::TicketBulkClosure, ticket_ids: success_ticket_ids,
        disable_notification: args[:disable_notification], action: args[:action].to_sym)
    end

    def log_failed_tickets(args, failed_ids)
      Rails.logger.info "Ticket :: #{args[:action]} failed :: Account: #{Account.current.id} Ticket display ids: #{failed_ids}"
    end
  end
end
