# frozen_string_literal: true

class BulkImportProcessor < BaseWorker
  sidekiq_options queue: :fs_bulk_import, retry: 0

  def perform(args)
    begin
      ::Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3!
      job_id = args[:job_id]
      payload_json = args[:payload_json]
      user_id = args[:user_id]
      bulk_action_name = args[:bulk_action_name]
      account_id = ::Account.current.id
      @job = ::BulkImportJob.find_by!(job_id: job_id)
      ::Rails.logger.info "BulkImportProcessor started: job_id=#{job_id} entity_type=#{@job.entity_type} total_records=#{@job.total_records} account_id=#{account_id} user_id=#{user_id} bulk_action_name=#{bulk_action_name}"
      @job.mark_as_processing!
      payload_data = ::JSON.parse(payload_json)
      process_records(@job, payload_data, user_id, bulk_action_name)
      ::Rails.logger.info "BulkImportProcessor completed: job_id=#{job_id} total_records=#{@job.total_records} account_id=#{account_id} user_id=#{user_id} bulk_action_name=#{bulk_action_name}"
    rescue => e
      ::Rails.logger.error "BulkImportProcessor failed: job_id=#{job_id} error=#{e.message} account_id=#{account_id} user_id=#{user_id} bulk_action_name=#{bulk_action_name}"
      @job.mark_as_failure!
      raise e
    end
  end

  private

  def process_records(job, payload_data, user_id, bulk_action_name)
    batch_size = batch_size_for_config
    batch_count = (payload_data.size.to_f / batch_size).ceil
    ::Rails.logger.info "BulkImportProcessor batching records: job_id=#{job.job_id} batch_size=#{batch_size} batch_count=#{batch_count} total_records=#{payload_data.size}"

    batch_jobs = build_batch_jobs(job, payload_data, batch_size, user_id, bulk_action_name)
    enqueue_batch_jobs(job.job_id, batch_jobs)
  end

  def batch_size_for_config
    (::BULK_IMPORT_CONFIG[:batch_size].to_i).nonzero? || 1
  end

  def build_batch_jobs(job, payload_data, batch_size, user_id, bulk_action_name)
    payload_data.each_slice(batch_size).with_index.map do |batch_records, batch_index|
      build_batch_job(job, batch_records, batch_index, batch_size, user_id, bulk_action_name)
    end
  end

  def build_batch_job(job, batch_records, batch_index, batch_size, user_id, bulk_action_name)
    {
      job_id: job.job_id,
      entity_type: job.entity_type,
      batch_json: batch_records.to_json,
      start_index: batch_index * batch_size,
      total_records: job.total_records,
      user_id: user_id,
      account_id: ::Account.current.id,
      bulk_action_name: bulk_action_name
    }
  end

  def enqueue_batch_jobs(job_id, batch_jobs)
    job_ids = ::BulkImport::JobEnqueuer.push_bulk(::BulkImportBatchProcessor, batch_jobs)
    ::Rails.logger.info "BulkImportProcessor enqueued #{job_ids.size} batch jobs: job_id=#{job_id}"
  end
end
