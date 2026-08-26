# frozen_string_literal: true

module BulkImport
  class JobStatusService < ApplicationService
    Result = Struct.new(:success?, :json_response, :status_code)

    def initialize(account_id:, job_id:)
      @account_id = account_id
      @job_id = job_id
    end

    def fetch_job_status
      # Return from cache if available
      cached_status = BulkImport::CacheService.get_job_status(job_id, account_id)
      return Result.new(true, cached_status, :ok) if cached_status

      job = find_job
      unless job
        error_response = {
          error: {
            code: 'job_not_found',
            message: "Job with ID '#{@job_id}' not found"
          }
        }
        return Result.new(false, error_response.to_json, :not_found)
      end

      job_response = build_job_response(job)

      # Cache only non-terminal statuses
      unless job.completed?
        begin
          status_hash = JSON.parse(job_response, symbolize_names: true)
          BulkImport::CacheService.cache_job_status(job_id, account_id, status_hash)
        rescue => e
          Rails.logger.error "BulkImport::JobStatusService cache write failed: job_id=#{job_id} account_id=#{account_id} error=#{e.class}: #{e.message}"
          raise
        end
      end
      Result.new(true, job_response, :ok)
    end

    private

    attr_reader :account_id, :job_id

    def find_job
      BulkImportJob
        .find_by(job_id: job_id)
    end

    def build_job_response(job)
      if job.completed?
        BulkImport::JobStatusBlueprint.render(job, view: :completed)
      else
        BulkImport::JobStatusBlueprint.render(job, view: :processing_or_queued)
      end
    end
  end
end
