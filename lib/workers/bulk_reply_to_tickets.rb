class Workers::BulkReplyToTickets < BaseWorker
  sidekiq_options queue: :bulk_reply_tickets

  def perform(params)
    # to mimick an import like bulk action scenario but not actually disabling any email notifications
    EmailNotification.invalid_disable!(Account.current)
    ServiceBot::VaNotification.disable!(Account.current.id)
    performer = Helpdesk::BulkReplyTickets.new(params)
    set_current_user(params)
    performer.act
    performer.cleanup!
  ensure
    EmailNotification.enable!(Account.current)
    ServiceBot::VaNotification.enable!(Account.current.id)
  end

end