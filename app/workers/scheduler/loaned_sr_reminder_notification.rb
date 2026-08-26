module Scheduler
  class LoanedSrReminderNotification < BaseWorker
    include Catalog::TaskSchedulerMethods
    sidekiq_options queue: :task_scheduler

    def perform(args)          
      account = Account.current
      service_request = account.tickets.request_type_tickets.find_by(id: args[:service_request_id])
      return unless service_request && !(service_request.spam? || service_request.deleted? || service_request.status == ::Ticket::TicketField::TicketStatus::CLOSED)
      req_item = service_request.requested_catalog_items.first
      return unless req_item
      
      if req_item.delivered? && req_item.loaned?
        requester_delivered_item_reminder_notification(account,service_request.requester,service_request,req_item,args[:reminder])
        SidekiqWorker.enqueue(Scheduler::TaskScheduler,schedule_args(account,req_item.from_date,req_item.to_date,service_request.id,false,"sc_lr".freeze))
      end
    end

    private

    def requester_delivered_item_reminder_notification(account,addressed_to,ticket,requested_item,reminder)
      begin
        to_date = requested_item.to_date.in_time_zone(addressed_to.time_zone)
        subject = reminder ? "Item return reminder - #{ticket.subject}" : "Item past return date - #{ticket.subject}"
        params = {
          :recipients => addressed_to.email,
          :addressed_to => addressed_to.name,
          :subject => subject,
          :return_time => to_date.strftime(account.date_type(:short_day_with_month_and_time)),
          :item_name => requested_item.item.name,
          :ticket_id => ticket.display_id,
          service_desk_name: account.portal_name,
          :reminder => reminder
        }
        Itil::Notifier.send_with_sidekiq(:requester_delivered_item_reminder_notification, params)
      rescue => e
        NewRelic::Agent.notice_error(e,{ :account_id => account.id, :notification => "requester_delivered_item_return_reminder_notification" })
      end
    end
  end
end