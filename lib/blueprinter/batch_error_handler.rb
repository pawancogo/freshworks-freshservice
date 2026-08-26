# frozen_string_literal: true

# require_relative 'default_batch_error_handler'

module Blueprinter
  # ITILDesk-specific batch error handler for SafeCollectionRendering
  #
  # Extends DefaultBatchErrorHandler with ITILDesk-specific functionality:
  # - Account context in logging
  # - NewRelic error reporting
  # - ITILDesk-specific log formatting
  #
  # Usage:
  #   config.collection_error_handler = Blueprinter::BatchErrorHandler
  class BatchErrorHandler < DefaultBatchErrorHandler
    def call
      super
      log_itildesk_summary
    end

    private

    def log_itildesk_summary
      account_context = build_account_context
      model = model_name || 'Record'
      Rails.logger.info("#{model}SafeRendering - #{account_context}Failed IDs: #{failed_ids.inspect}, Total failed: #{failed_count}, Total safe: #{successful_count}")
    end

    def build_account_context
      "acc_id #{Account.current.id rescue 'unknown'} - "
    end

    def report_to_monitoring
      report_to_newrelic
    end

    def report_to_newrelic
      error_context = build_newrelic_context
      NewRelic::Agent.notice_error(batch_error, error_context)
    end

    def build_newrelic_context
      context = batch_context.dup
      context[:message] = "#{model_name} batch serialization error - #{failed_count}/#{total_count} items failed"

      # Add account context if available
      context[:account_id] = Account.current.id if defined?(Account) && Account.current

      context
    end
  end
end
