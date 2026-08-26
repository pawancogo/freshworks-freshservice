# frozen_string_literal: true
module Export
  class PcrBatchExport < BaseWorker
    sidekiq_options queue: :pcr_batch_export

    def perform(params)
      ::Itil::PcrBatchExportWorker.new(params).export_itil_data
    end
  end
end
