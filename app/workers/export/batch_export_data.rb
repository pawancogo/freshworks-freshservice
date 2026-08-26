# frozen_string_literal: true
class Export::BatchExportData < BaseWorker
  sidekiq_options queue: :data_batch_export, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

  def perform(params)
    Current::AttachmentUrlExtension.enable_url_extension! if Account.current.extended_attachment_expiry? # for tickets
    params[:is_archived] ? Helpdesk::ExportArchivedBatchDataWorker.new(params).export_data : Helpdesk::ExportBatchDataWorker.new(params).export_data
  end

  def terminate_job(args = [{}])
    error_message = args.first['exception'] rescue 'No exception specified'
    Account.current.data_exports.find_by(id: args.first[:data_export_id])&.terminated!(error_message) # data_backup/archived_data_backup
    super(args)
  end
end
