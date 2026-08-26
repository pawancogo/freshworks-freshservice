class Export::TicketsExport < BaseWorker
  
  sidekiq_options queue: :ticketExportQueue, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

  def perform(export_params)
    if Account.current.archived_ticket_export? && export_params[:filter_name].eql?('archived_tickets')
      Helpdesk::ArchivedTicketsExportWorker.new(export_params).perform
    else
      ::Ticket::AdvancedTicketsExportWorker.new(export_params).perform
    end
  end
end