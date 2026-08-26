class Export::ExportData < BaseWorker
  
  sidekiq_options queue: :data_export, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION

  def perform(params)
    Current::AttachmentUrlExtension.enable_url_extension! if Account.current.extended_attachment_expiry? # for non-ticket modules
    Helpdesk::ExportDataWorker.new(params).perform
  end

  def terminate_job(args)
    error_message = args.first['exception'] rescue 'No exception specified'
    Account.current.data_exports.find_by(id: args.first[:export_id].to_i)&.terminated!(error_message)
    super(args)
  end
end
