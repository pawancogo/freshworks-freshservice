# frozen_string_literal: true
class BulkImportRecordProcessor < BaseWorker
  sidekiq_options queue: :fs_bulk_import, retry: 3

  # Error code mappings
  EXCEPTION_ERROR_CODES = {
    ::ArgumentError => 1001
  }.freeze

  PARENT_ENTITY_ERROR_CODE = 2001 # e.g., ticket_creation_failed, problem_update_failed
  CHILD_ENTITY_ERROR_CODE = 2002 # e.g., note_creation_failed, attachment_creation_failed

  # Matches error codes like ticket_creation_failed, note_update_failed, etc.
  ENTITY_ERROR_PATTERN = /\A\w+_(creation|update)_failed\z/.freeze
  PARENT_ENTITIES = %w[ticket agent requester].freeze

  GENERIC_EXCEPTION_ERROR_CODE = 1000
  GENERIC_RESPONSE_ERROR_CODE = 2000

  def perform(args)
    begin
      job_id = args[:job_id]
      entity_type = args[:entity_type]
      record_index = args[:record_index]
      total_records = args[:total_records]
      user_id = args[:user_id]
      bulk_action_name = args[:bulk_action_name]
      record_data = ::JSON.parse(args[:record_json])
      account_id = ::Account.current.id
      ::Rails.logger.debug "BulkImportRecordProcessor started: job_id=#{job_id} entity_type=#{entity_type} record_index=#{record_index} account_id=#{account_id} user_id=#{user_id}"
      job_record = find_or_create_job_record(job_id, account_id, record_index)
      process_record(job_record, job_id, entity_type, record_data, record_index, account_id, user_id, bulk_action_name)
    rescue => e
      handle_processing_error(job_record, e, job_id, record_index, entity_type) if job_record
      ::Rails.logger.error "BulkImportRecordProcessor failed: job_id=#{job_id} record_index=#{record_index} error=#{e.message} account_id=#{account_id} user_id=#{user_id}"
      raise e
    ensure
      update_counters_if_needed(job_id, account_id, total_records, user_id)
    end
  end

  private

  def process_record(job_record, job_id, entity_type, record_data, record_index, account_id, user_id, bulk_action_name)
    begin
      Current::PartnerMigration.enable_partner_migration!
      Current::MigrationQueue.enable_migration_queue!
      normalize_tags!(record_data)
      entity_data = process_entity(job_id, entity_type, record_data, account_id, user_id, bulk_action_name)
      raise ::ArgumentError, 'invalid data' if entity_data[:id].nil? && entity_data[:errors].blank?
      handle_entity_result(job_record, entity_data, job_id, record_index, entity_type)
    rescue => e
      handle_processing_error(job_record, e, job_id, record_index, entity_type)
    ensure
      EmailNotification.enable!(::Account.current)
      Current::PartnerMigration.disable_partner_migration! # to avoid other processes using the same thread to use the bulk api patch
    end
  end

  def process_entity(job_id, entity_type, record_data, account_id, user_id, bulk_action_name)
    args = {
      job_id: job_id,
      payload_json: ::JSON.parse(record_data.to_json),
      account_id: account_id,
      user_id: user_id,
      bulk_action_name: bulk_action_name
    }
    processor = ::BulkImport::Processors::EntityProcessorFactory.get_processor(entity_type.to_sym, args)
    processor.process_entity
  end

  def handle_entity_result(job_record, entity_data, job_id, record_index, entity_type)
    if entity_data[:errors].present?
      handle_entity_errors(job_record, entity_data[:errors], job_id, record_index, entity_type)
    else
      handle_entity_success(job_record, entity_data, job_id, record_index, entity_type)
    end
  end

  def handle_entity_errors(job_record, errors, job_id, record_index, entity_type)
    primary_error_code = determine_error_code(errors)
    ::Rails.logger.warn "BulkImportRecord processing failed: job_id=#{job_id} record_index=#{record_index} entity_type=#{entity_type} error_code=#{primary_error_code}"
    job_record.mark_as_failure!(primary_error_code, nil, { errors: errors })
  end

  def handle_entity_success(job_record, entity_data, job_id, record_index, entity_type)
    job_record.mark_as_success!(entity_data[:id], entity_type)
    ::Rails.logger.debug "BulkImportRecord processed successfully: job_id=#{job_id} record_index=#{record_index} entity_type=#{entity_type} entity_id=#{entity_data[:id]}"
  end

  def handle_processing_error(job_record, error, job_id, record_index, entity_type)
    error_code = extract_error_code(error)
    Rails.logger.warn "BulkImportRecord processing failed: job_id=#{job_id} record_index=#{record_index} entity_type=#{entity_type} error_code=#{error_code} error=#{error.message}"
    error_details = { backtrace: error.backtrace } unless error.is_a?(::ArgumentError)
    job_record&.mark_as_failure!(error_code, error.message, error_details)
  end

  def normalize_tags!(record_data)
    # Sort tags alphabetically if present
    return unless record_data['tags'].is_a?(::Array) && record_data['tags'].any?
    record_data['tags'] = record_data['tags'].map(&:to_s).sort
  end

  # Error code extraction
  def extract_error_code(exception)
    ::BulkImportRecordProcessor::EXCEPTION_ERROR_CODES[exception.class] || ::BulkImportRecordProcessor::GENERIC_EXCEPTION_ERROR_CODE
  end

  # Counter and context management
  def should_update_counters?(job_id, account_id, total_records)
    # Only update when all records are processed (Redis counters are real-time)
    bulk_import_job_counters_redis_key = "bulk_import_job:#{account_id}:#{job_id}:counters"
    success_count = ::BaseRedis.get_value_from_hash_key(bulk_import_job_counters_redis_key, 'success_count').to_i
    failure_count = ::BaseRedis.get_value_from_hash_key(bulk_import_job_counters_redis_key, 'failure_count').to_i
    processed_count = success_count + failure_count
    processed_count >= total_records
  end

  def find_or_create_job_record(job_id, account_id, record_index)
    ::BulkImportJobRecord.find_or_create_by(
      job_id: job_id,
      account_id: account_id,
      record_index: record_index
    ) do |record|
      record.status = ::BulkImportJobRecord.statuses[:processing]
      record.created_at = ::Time.current
      record.updated_at = ::Time.current
    end
  end

  def update_counters_if_needed(job_id, account_id, total_records, user_id)
    return unless should_update_counters?(job_id, account_id, total_records)
    job = ::BulkImportJob.find_by!(job_id: job_id, account_id: account_id)
    job.update_counters!
    ::Rails.logger.info "BulkImportRecordProcessor job completed: job_id=#{job_id} user_id=#{user_id}"
  end

  # Error response processing
  def determine_error_code(errors)
    return ::BulkImportRecordProcessor::PARENT_ENTITY_ERROR_CODE if parent_entity_error?(errors)
    return ::BulkImportRecordProcessor::CHILD_ENTITY_ERROR_CODE if child_entity_error?(errors)
    ::BulkImportRecordProcessor::GENERIC_RESPONSE_ERROR_CODE
  end

  def parent_entity_error?(errors)
    errors.any? do |error|
      error_code = extract_error_code_from_error(error)
      error_code.match?(ENTITY_ERROR_PATTERN) && PARENT_ENTITIES.any? { |prefix| error_code.start_with?("#{prefix}_") }
    end
  end

  def child_entity_error?(errors)
    errors.any? do |error|
      error_code = extract_error_code_from_error(error)
      error_code.match?(ENTITY_ERROR_PATTERN) && PARENT_ENTITIES.none? { |prefix| error_code.start_with?("#{prefix}_") }
    end
  end

  def extract_error_code_from_error(error)
    (error[:code] || error['code']).to_s
  end
end
