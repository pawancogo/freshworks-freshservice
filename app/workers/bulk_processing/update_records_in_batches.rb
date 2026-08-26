# frozen_string_literal: true
module BulkProcessing
  class UpdateRecordsInBatches < BaseWorker
    sidekiq_options queue: :update_all_batch_perform, retry: 3

    def perform(args)
      begin
        args.deep_symbolize_keys!
        Rails.logger.tagged("UpdateRecordsInBatches=>#{Account.current.id}") { Rails.logger.info("class_name: #{args[:class_name]}, updates_hash: #{args[:updates_hash]}, conditions: #{args[:conditions]}, options: #{args[:options]}") }
        args[:class_name].constantize.update_all_in_batches_async(args[:updates_hash], args[:conditions], args[:options])
      rescue => err
        Rails.logger.info "UpdateRecordsInBatches: Error => #{err}\n Backtrace: #{err.backtrace}"
      end
    end
  end
end
