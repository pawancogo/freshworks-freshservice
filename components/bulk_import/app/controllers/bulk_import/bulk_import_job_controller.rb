# frozen_string_literal: true

module BulkImport
  class BulkImportJobController < ApiApplicationController
    skip_before_action :before_load_object, :load_object, :after_load_object
    before_action :set_entity_type
    before_action :check_db_bottleneck, only: [:bulk]

    def bulk
      ::Rails.logger.info "request_id=#{request.uuid} BulkImport request started: entity_type=#{bulk_import_entity_type} content_length=#{request.content_length} account_id=#{current_account.id} user_id=#{@current_user.id}"

      return unless valid_request

      job = process_and_schedule_job
      ::Rails.logger.info "BulkImport job created successfully: job_id=#{job.job_id} entity_type=#{job.entity_type} total_records=#{job.total_records} account_id=#{current_account.id} user_id=#{@current_user.id}"
      render_job_response(job)
    end

    def bulk_job_status
      job_status_service = BulkImport::JobStatusService.new(
        account_id: current_account.id,
        job_id: params[:job_id]
      )
      result = job_status_service.fetch_job_status
      @json_response = result.json_response
      render '/json_response', status: result.status_code
    end

    private

    def set_entity_type
      @entity_type = params[:entity_type]
    end

    def bulk_import_entity_type
      @entity_type.singularize
    end

    def validate_request
      errors = []
      # Validate payload size
      max_payload_mb = ::BULK_IMPORT_CONFIG[:max_payload_size_in_MB].to_i
      max_payload_size = max_payload_mb.megabytes
      if payload_too_large?(max_payload_size)
        errors << {
          code: 'payload_too_large',
          message: "Payload size exceeds #{max_payload_mb}MB limit"
        }
      end
      # Validate payload presence
      if request.raw_post.blank?
        errors << {
          code: 'empty_payload',
          message: 'Request body is empty'
        }
      end
      # Validate migration token
      unless migration_token_present?
        errors << {
          code: 'missing_migration_token',
          message: 'X-FW-Partner-Migration header is required'
        }
      end
      errors
    end

    def migration_token_present?
      request.headers['X-FW-Partner-Migration'].present?
    end

    def validate_payload
      validation_result = ::BulkImport::ValidationService.call(
        payload: request.raw_post,
        entity_type: bulk_import_entity_type
      )

      if validation_result.success?
        {
          errors: [],
          validation_result: validation_result
        }
      else
        {
          errors: validation_result.errors,
          validation_result: nil
        }
      end
    end

    def create_bulk_import_job(validation_result)
      job = ::BulkImportJob.create!(
        account_id: current_account.id,
        entity_type: validation_result.entity_type,
        total_records: validation_result.total_records,
        status: :queued
      )
      ::Rails.logger.info "BulkImportJob created: job_id=#{job.job_id} entity_type=#{job.entity_type} total_records=#{job.total_records} account_id=#{current_account.id}"
      job
    end

    def schedule_bulk_import_processing(job, validation_result, user_id)
      ::Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3!
      jid = ::BulkImport::JobEnqueuer.enqueue(::BulkImportProcessor, {
        job_id: job.job_id,
        payload_json: validation_result.payload_data.to_json,
        user_id: user_id,
        bulk_action_name: bulk_action_name
      })

      if jid.blank?
        ::Rails.logger.error "BulkImport job enqueue failed: job_id=#{job.job_id} - jid is blank"
        raise ::StandardError, 'Failed to enqueue bulk import job'
      end

      ::Rails.logger.info "BulkImport job enqueued: job_id=#{job.job_id} jid=#{jid} account_id=#{current_account.id}"
      jid
    end

    def render_job_response(job)
      @json_response = {
        job_id: job.job_id,
        status: job.status,
        entity_type: job.entity_type,
        total_records: job.total_records,
        created_at: job.created_at.iso8601
      }.to_json
      render '/json_response', status: :accepted
    end

    def render_validation_errors(errors)
      # Always return only the first error
      first_error = errors.first || { code: 'unknown_error', message: 'An unknown error occurred' }
      @json_response = {
        code: first_error[:code] || first_error['code'],
        message: first_error[:message] || first_error['message']
      }.to_json
      render '/json_response', status: :bad_request
    end

    def payload_too_large?(max_payload_size)
      return false unless request.content_length
      request.content_length > max_payload_size
    end

    def valid_request
      request_errors = validate_request
      if request_errors.any?
        render_validation_errors(request_errors)
        return false
      end
      @payload_result = validate_payload
      if @payload_result[:errors].any?
        render_validation_errors(@payload_result[:errors])
        return false
      end
      true
    end

    def process_and_schedule_job
      validation_result = @payload_result[:validation_result]
      job = create_bulk_import_job(validation_result)
      schedule_bulk_import_processing(job, validation_result, @current_user.id)
      job
    end

    def check_db_bottleneck
      shard_name = current_account.from_shard
      return unless InfraAlertProcessor::ProcessRdsAlert.having_bottleneck?(shard_name)
      ::Rails.logger.warn "DB Bottleneck detected: Rejecting bulk import request - shard_name=#{shard_name} account_id=#{current_account.id} user_id=#{@current_user.id}"
      @json_response = {
        code: 'service_unavailable',
        message: 'Service temporarily unavailable'
      }.to_json
      render '/json_response', status: :service_unavailable
    end

    def bulk_action_name
      ::BulkImportConcern::BULK_API_METHOD_ACTION_MAPPING[request.method] || raise(::ArgumentError, "Invalid request method for bulk API: #{request.method}")
    end
  end
end
