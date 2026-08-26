# frozen_string_literal: true
class BulkImportJobRecord < ApplicationRecord
  self.table_name = 'bulk_import_job_records'
  self.primary_key = :id
  belongs_to_account
  belongs_to :bulk_import_job, primary_key: :job_id, foreign_key: :job_id, optional: true

  validates :account_id, presence: true
  validates :job_id, presence: true
  validates :record_index, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :status, presence: true

  enum status: {
    success: 1,
    failure: 2,
    processing: 3
  }

  scope :by_account, ->(account_id) { where(account_id: account_id) }
  scope :by_job, ->(job_id) { where(job_id: job_id) }
  scope :by_status, ->(status) { where(status: status) }
  scope :successful, -> { where(status: statuses[:success]) }
  scope :failed, -> { where(status: statuses[:failure]) }

  enum created_entity_type: ::BulkImport::ENTITY_TYPE_HASH

  def mark_as_success!(entity_id, entity_type)
    update!(
      status: :success,
      created_entity_id: entity_id,
      created_entity_type: entity_type,
      error_code: nil,
      error_message: nil,
      error_details: nil
    )
    bulk_import_job.increment_bulk_job_success_count!
  end

  def mark_as_failure!(error_code, error_message, error_details = nil)
    update!(
      status: :failure,
      error_code: error_code,
      error_message: error_message,
      error_details: error_details,
      created_entity_id: nil,
      created_entity_type: nil
    )
    bulk_import_job.increment_bulk_job_failure_count!
  end


  def formatted_error
    return nil unless failure?
    {
      code: error_code,
      message: error_message
    }
  end
end
