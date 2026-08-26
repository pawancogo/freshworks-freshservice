# frozen_string_literal: true
class BulkImportJob < ApplicationRecord
  self.table_name = 'bulk_import_jobs'
  self.primary_key = :id

  belongs_to_account
  has_many :bulk_import_job_records, primary_key: :job_id, foreign_key: :job_id, dependent: :destroy

  before_validation :generate_job_id, on: :create
  after_update :clear_job_status_cache, if: :saved_change_to_status?

  validates :account_id, presence: true
  validates :entity_type, presence: true
  validates :total_records, presence: true, numericality: { greater_than: 0 }
  validates :job_id, presence: true, uniqueness: { scope: :account_id }

  enum status: {
    queued: 1,
    processing: 2,
    success: 3,
    failure: 4,
    success_with_failure: 5
  }

  enum entity_type: ::BulkImport::ENTITY_TYPE_HASH

  # Maps entity types to their API path segments
  ENTITY_API_PATHS = %w[tickets notes requesters agents].freeze

  def self.supported_bulk_api_paths
    ENTITY_API_PATHS
  end

  def completed?
    success? || failure? || success_with_failure?
  end

  def status_name
    status.humanize
  end

  def mark_as_success!
    update!(
      status: :success,
      completed_at: Time.current
    )
  end

  def mark_as_failure!
    update!(
      status: :failure,
      completed_at: Time.current
    )
  end

  def mark_as_success_with_failure!
    update!(
      status: :success_with_failure,
      completed_at: Time.current
    )
  end

  def mark_as_processing!
    update!(status: :processing)
  end

  def update_counters!
    # Get counts from Redis (atomic operations)
    success_count = bulk_job_success_count_from_cache
    failure_count = bulk_job_failure_count_from_cache

    update!(
      processed_records: success_count + failure_count,
      successful_records: success_count,
      failed_records: failure_count
    )

    # Finalize job status since we know all records are processed
    if failed_records > 0 && successful_records > 0
      mark_as_success_with_failure!
    elsif failed_records == total_records
      mark_as_failure!
    else
      mark_as_success!
    end
    # Clean up Redis keys since job is complete
    reset_bulk_job_counters_cache!
  end

  def increment_bulk_job_success_count!(amount = 1)
    BaseRedis.incr_value_of_hash_key(bulk_import_job_counters_redis_key, 'success_count', amount)
  end

  def increment_bulk_job_failure_count!(amount = 1)
    BaseRedis.incr_value_of_hash_key(bulk_import_job_counters_redis_key, 'failure_count', amount)
  end

  def bulk_job_success_count_from_cache
    BaseRedis.get_value_from_hash_key(bulk_import_job_counters_redis_key, 'success_count').to_i
  end

  def bulk_job_failure_count_from_cache
    BaseRedis.get_value_from_hash_key(bulk_import_job_counters_redis_key, 'failure_count').to_i
  end

  def reset_bulk_job_counters_cache!
    BaseRedis.remove_key(bulk_import_job_counters_redis_key)
  end

  private

  def bulk_import_job_counters_redis_key
    "bulk_import_job:#{account_id}:#{job_id}:counters"
  end

  private

  def generate_job_id
    self.job_id = SecureRandom.uuid if job_id.blank?
  end

  def clear_job_status_cache
    BulkImport::CacheService.clear_job_status(job_id, account_id)
  end
end
