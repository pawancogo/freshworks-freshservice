# frozen_string_literal: true
module Export
  class CompleteExportWorker < BaseWorker
    sidekiq_options queue: :data_batch_export, termination_period: 1.day.to_i # 259200 sec

    def perform(params)
      params[:is_archived] ? Helpdesk::CompleteArchivedExport.new(params).perform_export_completion : Helpdesk::CompleteExport.new(params).perform_export_completion
    end
  end
end
