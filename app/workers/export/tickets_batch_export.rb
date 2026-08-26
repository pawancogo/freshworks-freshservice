# frozen_string_literal: true
module Export
  class TicketsBatchExport < BaseWorker
    sidekiq_options queue: :ticket_batch_export, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

    def perform(params)
      params[:is_archived] ? ::Ticket::ArchivedTicketsBatchExportWorker.new(params).export_tkts_data :  ::Ticket::TicketsBatchExportWorker.new(params).export_tkts_data
    end

    def terminate_job(args)
      error_message = args.first['exception'] rescue 'No exception specified'
      Account.current.data_exports.find_by(id: args.first[:data_export_id].to_i)&.terminated!(error_message)
      super(args)
    end
  end
end
