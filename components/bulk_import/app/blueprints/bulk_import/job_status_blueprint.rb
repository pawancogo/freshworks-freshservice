# frozen_string_literal: true

module BulkImport
  class JobStatusBlueprint < ApplicationBlueprint
    view :processing_or_queued do
      field(:job_id) { |job| job.job_id }
      field(:status) { |job| job.status }
      field(:entity_type) { |job| job.entity_type.pluralize }
      field :summary do |job|
        {
          total_records: job.total_records,
          processed_records: job.processed_records || 0,
          successful_records: job.successful_records || 0,
          failed_records: job.failed_records || 0
        }
      end
      field(:created_at) { |job| job.created_at.iso8601 }
      field(:updated_at) { |job| job.updated_at.iso8601 }
    end
    view :completed do
      include_view :processing_or_queued
      field(:started_at) { |job| job.created_at.iso8601 }
      field(:completed_at) { |job| job.completed_at&.iso8601 }
      field :success_records do |job|
        success_records = job.bulk_import_job_records.successful.order(:record_index)
        BulkImport::SuccessRecordBlueprint.render_as_hash(success_records, view: :job_status)
      end
      field :failed_records do |job|
        failed_records = job.bulk_import_job_records.failed.order(:record_index)
        BulkImport::FailedRecordBlueprint.render_as_hash(failed_records, view: :job_status)
      end
    end
  end
end
