# frozen_string_literal: true

class ItamMigration < ApplicationRecord
  not_sharded

  self.table_name  = 'itam_migrations'
  self.primary_key = :id

  MIGRATION_STATUSES = {
    pending:  0,
    queued:   1,
    running:  2,
    success:  3,
    failed:   4,
    skipped:  5
  }.freeze

  MIGRATION_STATUSES_BY_ID = MIGRATION_STATUSES.invert.freeze

  MIGRATION_TYPES = {
    migrate:  0,
    rollback: 1
  }.freeze

  MIGRATION_TYPES_BY_ID = MIGRATION_TYPES.invert.freeze

  # Both integer-backed; aligns with DataMigration / DataMigrationConstants convention.
  enum status:         MIGRATION_STATUSES
  enum migration_type: MIGRATION_TYPES

  validates :account_id,      presence: true
  validates :migration_type,  presence: true

  # .pending and .failed come for free from the enum above.
  scope :for_batch,   ->(batch_id)   { where(batch_id: batch_id) }
  scope :by_account,  ->(account_id) { where(account_id: account_id) }

  def mark_running!(pre_state = nil)
    update!(
      status:          :running,
      started_at:      Time.current,
      snapshot_before: pre_state
    )
  end

  # post_state — a Hash representing the account's ITAM state after migration.
  def mark_success!(post_state = nil)
    update!(
      status:         :success,
      completed_at:   Time.current,
      snapshot_after: post_state
    )
  end

  # error — any Ruby Exception instance.
  def mark_failed!(error, post_state = nil)
    now = Time.current
    update!(
      status:         :failed,
      started_at:     started_at || now,
      completed_at:   now,
      snapshot_after: post_state,
      error_info:   {
        error_class: error.class.name,
        message:     error.message,
        backtrace:   Array(error.backtrace).first(5)
      }
    )
  end

  # reasons — String or Array describing why this account was skipped.
  def mark_skipped!(reasons)
    update!(
      status:     :skipped,
      error_info: { reasons: Array(reasons) }
    )
  end
end
