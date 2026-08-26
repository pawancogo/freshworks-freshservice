# frozen_string_literal: true
module Ticket::MigrationDateValConcern
  extend ActiveSupport::Concern

  included do
    validates :updated_at, date_time: { allow_nil: true }
    validate :valid_created_at?, if: :created_at
    validate :valid_updated_at?, if: -> { created_at && updated_at }
  end

  def valid_created_at?
    errors.add(:created_at, :lt_now) if created_at > Time.zone.now.utc.to_fs(:db)
  end

  def valid_updated_at?
    errors.add(:updated_at, :gt_updated_and_lt_now) if ( created_at > updated_at ) || ( updated_at > Time.zone.now.utc )
  end
end
