# frozen_string_literal: true
class Software::SaasAppDataProcessor < BaseWorker
  sidekiq_options queue: :saas_app_data_processor
  RETRY_LIMIT = 2
  include Software::SaasAppProcessor
  include Software::Error
  include Software::SaasDiscovery

  def perform(args)
    begin
      properties = Properties.new(args)
      create_applications(properties)
    rescue ActiveRecord::RecordNotFound, ActionController::UnpermittedParameters, SaasProcessorError => e
      Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: Account: #{Account.current.id} Failed while processing app message - #{e.message} at #{e.backtrace.first} in payload #{properties.payload}")
      set_failure(e, args, properties)
    rescue => e
      if args[:retry_count].to_i >= RETRY_LIMIT
        set_failure(e, args, properties)
        Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: Account: #{Account.current.id} Failed while processing app message - #{e.message} at #{e.backtrace.first}")
      else
        Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: Account: #{Account.current.id} Failed while processing app message - #{e.message} at #{e.backtrace.first} | Retry Count : #{args[:retry_count].to_i}")
        args[:retry_count] = args[:retry_count].to_i + 1
        SidekiqWorker.enqueue_at(((args[:retry_count]**4) + 15 + (rand(10) * (args[:retry_count] + 1))).second.from_now, Software::SaasAppDataProcessor, args) # Formula used by the automatic job retry in sidekiq is used to calculate interval
      end
    ensure
      if properties
        properties.total_count = 1
        SyncStatus.push_sync_status(properties)
      end
    end
  end

  def set_failure(error, args, properties)
    return unless properties
    properties.failure_count += 1
    error_response = build_error_response if @errors.present?
    properties.errors_hash << { error_hash: error_response || [ { message: error.message, code: :unexpected_error, field: nil } ], payload: properties.payload || args }
  end
end
