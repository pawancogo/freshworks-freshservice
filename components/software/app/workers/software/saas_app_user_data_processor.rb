# frozen_string_literal: true
class Software::SaasAppUserDataProcessor < BaseWorker
  sidekiq_options queue: :saas_app_data_processor
  RETRY_LIMIT = 3
  include Software::SaasAppUserProcessor
  include Software::Error
  include Software::SaasDiscovery

  def perform(args)
    begin
      properties = Properties.new(args)
      Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: payload_type not present.") && return if args[:payload_type].blank?
      args[:payload] = properties.payload
      process_payload(args, properties)
    rescue ActiveRecord::RecordNotFound, ActionController::UnpermittedParameters, SaasProcessorError => e
      Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: Account: #{Account.current.id} Failed while processing app user message - #{e.message} at #{e.backtrace.first(10)} in payload #{args[:payload]}")
      set_failure(e.message, args, properties)
    rescue => e
      if args[:retry_count].to_i >= RETRY_LIMIT
        set_failure("Unhandled Exception: #{e.message}.  Correlation ID: #{properties.correlation_id}", args[:payload], properties)
        Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: Account: #{Account.current.id} Failed while processing app user message - #{e.message} at #{e.backtrace.first(10)}")
      else
        Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: Account: #{Account.current.id} Failed while processing app user message - #{e.message} at #{e.backtrace.first(10)} | Retry Count: #{args[:retry_count].to_i}")
        args[:retry_count] = args[:retry_count].to_i + 1
        SidekiqWorker.enqueue_at(((args[:retry_count]**4) + 15 + (rand(10) * (args[:retry_count] + 1))).second.from_now, Software::SaasAppUserDataProcessor, args) # Formula used by the automatic job retry in sidekiq is used to calculate interval
      end
    ensure
      SyncStatus.push_sync_status(properties) if properties
    end
  end

  private

  def process_payload(args, properties)
    case args[:payload_type]
    when 'application_user'
      perform_application_user(args[:payload], properties)
    end
  end

  def perform_application_user(args, properties)
    Rails.logger.error("[#{properties.correlation_id}] SaaS Processor: Error: Account: #{Account.current.id} application_users field is missing in the args") && return unless args.key?(:application_users)
    if args[:application_users].size > Software::ApplicationUserConstants::MAX_ALLOWED_USER
      Rails.logger.info("[#{properties.correlation_id}] SaaS Processor: App users payload is greater than max limit #{Software::ApplicationUserConstants::MAX_ALLOWED_USER} Account: #{Account.current.id}; Proceeding with the limit and drop the rest")
      args[:application_users] = args[:application_users].slice(0, Software::ApplicationUserConstants::MAX_ALLOWED_USER)
    end
    properties.total_count = args[:application_users].size
    create_app_users(args, properties)
  end

  def set_failure(error_msg, args, properties)
    return unless properties
    if properties.success_count == 0 && properties.failure_count == 0
      set_failure_by_payload_type(error_msg, args, properties)
    else
      properties.failure_count += 1
    end
  end

  def set_failure_by_payload_type(error_msg, args, properties)
    error_response = build_error_response if @errors.present?
    users = (args[:payload_type] == 'application_user') ? args[:payload][:application_users] : args[:payload][:user_emails].split(',')
    users.each do |app_user|
      payload = (args[:payload_type] == 'application_user') ? app_user : { user_email: app_user, source: args[:payload][:source] }
      properties.errors_hash << { error_hash: error_response || [ { message: error_msg, code: :unexpected_error, field: nil } ], payload: payload }
      properties.failure_count += 1
    end
  end
end
