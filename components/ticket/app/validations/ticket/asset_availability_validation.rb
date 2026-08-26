# frozen_string_literal: true
class Ticket::AssetAvailabilityValidation < ApiValidation
  attr_accessor :location_id, :from_date, :to_date

  validates :from_date, :to_date, required: true, date_time: { allow_nil: false }
  validates :location_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: false, ignore_string: :allow_string_param }
  validate :from_and_to_date_value, if: -> { !errors.include?(:from_date) && !errors.include?(:to_date) }
  validate :validate_location, if: -> { location_id.present? && !errors.include?(:location_id) }

  def from_and_to_date_value
    time_now = Time.zone.now
    req_from_date = Time.zone.parse(from_date)
    req_to_date = Time.zone.parse(to_date)
    return if (req_from_date > time_now) && (req_to_date > req_from_date)
    errors.add(:from_date, :invalid_from_date)
    errors.add(:to_date, :invalid_to_date)
  end

  def validate_location
    location = Account.current.cmdb_locations.select(:id).find(location_id) rescue nil
    errors.add(:location_id, :invalid_location_id) unless location
  end
end
