# frozen_string_literal: true
module BulkProcessing
  class ExecMethodInBatches < BaseWorker
    sidekiq_options queue: :update_all_batch_perform, retry: 3

    def perform(args)
      begin
        args.deep_symbolize_keys!
        Rails.logger.tagged("ExecMethodInBatches=>#{Account.current.id}") { Rails.logger.info("class_name: #{args[:class_name]}, conditions: #{args[:conditions]}, options: #{args[:options]}") }
        args[:class_name].constantize.exec_method_in_batches_async(args[:conditions], args[:options])
      rescue => err
        Rails.logger.info "ExecMethodInBatches: Error => #{err}\n Backtrace: #{err.backtrace}"
        raise err
      end
    end
  end
end
