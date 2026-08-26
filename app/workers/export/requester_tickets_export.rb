class Export::RequesterTicketsExport < BaseWorker
  
  sidekiq_options queue: :ticketExportQueue, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

  def perform(export_params)
    Helpdesk::RequesterTicketsExportWorker.new(export_params).perform
  end

  def terminate_job(args = [{}])
    error_message = args.first['exception'] rescue 'No exception specified'
    Account.current.data_exports.find_by(user_id: User.current.try(:id), source: DataExport::EXPORT_TYPE[:ticket])&.terminated!(error_message)
    super(args)
  end
end
