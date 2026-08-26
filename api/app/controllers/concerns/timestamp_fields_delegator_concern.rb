# frozen_string_literal: true
module TimestampFieldsDelegatorConcern
  extend ActiveSupport::Concern

  included do
    validate :validate_created_at, if: -> { created_at.present? && id.blank? }
    validate :validate_updated_at, if: -> { updated_at.present? && id.blank? }

    def validate_created_at
      errors.add(:created_at, :not_gt_current_time, code: :invalid_date_params) unless valid_timestamp?(created_at)
    end

    def validate_updated_at
      errors.add(:updated_at, :not_gt_current_time, code: :invalid_date_params) unless valid_timestamp?(updated_at)
      errors.add(:updated_at, :invalid_updated_at, code: :invalid_date_params) if created_at.present? && !valid_timestamp?(created_at, updated_at)
    end

    def valid_timestamp?(time_a, time_b = Time.zone.now)
      time_a.to_time.utc <= time_b.to_time.utc
    end
  end
end
