# frozen_string_literal: true

class BulkImportBatchProcessor < BaseWorker
  sidekiq_options queue: :fs_bulk_import, retry: 0

  def perform(args)
    begin
      ::Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3!
      job_id = args[:job_id]
      entity_type = args[:entity_type]
      batch_json = args[:batch_json]
      start_index = args[:start_index]
      total_records = args[:total_records]
      user_id = args[:user_id]
      bulk_action_name = args[:bulk_action_name]
      batch_data = ::JSON.parse(batch_json)
      account_id = ::Account.current.id
      ::Rails.logger.info "BulkImportBatchProcessor started: job_id=#{job_id} entity_type=#{entity_type} batch_size=#{batch_data.size} start_index=#{start_index} account_id=#{account_id} user_id=#{user_id} bulk_action_name=#{bulk_action_name}"
      process_batch_records(
        job_id, entity_type, batch_data,
        start_index, account_id,
        total_records, user_id,
        bulk_action_name
      )
      ::Rails.logger.info "BulkImportBatchProcessor completed: job_id=#{job_id} batch_size=#{batch_data.size} start_index=#{start_index} account_id=#{account_id} user_id=#{user_id} bulk_action_name=#{bulk_action_name}"
    rescue => e
      ::Rails.logger.error "BulkImportBatchProcessor failed: job_id=#{job_id} start_index=#{start_index} error=#{e.message} account_id=#{account_id} user_id=#{user_id} bulk_action_name=#{bulk_action_name}"
      raise
    end
  end

  private

  def process_batch_records(job_id, entity_type, batch_data, start_index, account_id, total_records, user_id, bulk_action_name)
    # Prepare all record jobs
    record_jobs = []
    batch_index = 0
    while batch_index < batch_data.size
      record_data = batch_data[batch_index]
      record_index = start_index + batch_index
      ::Rails.logger.info "BulkImportBatchProcessor processing record: job_id=#{job_id} record_index=#{record_index} batch_index=#{batch_index} account_id=#{account_id}"
      record_jobs << {
        job_id: job_id,
        entity_type: entity_type,
        record_json: record_data.to_json,
        record_index: record_index,
        total_records: total_records,
        user_id: user_id,
        account_id: account_id,
        bulk_action_name: bulk_action_name
      }
      batch_index += 1
    end

    # Enqueue all records in bulk
    job_ids = ::BulkImport::JobEnqueuer.push_bulk(::BulkImportRecordProcessor, record_jobs)
    ::Rails.logger.info "BulkImportBatchProcessor enqueued #{job_ids.size} record jobs: job_id=#{job_id} start_index=#{start_index}"
  end
end
