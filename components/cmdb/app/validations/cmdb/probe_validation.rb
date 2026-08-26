#frozen_string_literal: true
class Cmdb::ProbeValidation < ApiValidation
  attr_accessor :location_id, :managed_by, :ad_user_field_mapping_id, :send_scan_report, :send_error_report, :send_inactive_report, :reports_user_ids, :report_at, :report_day

  validates :location_id, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true, allow_nil: true }
  validates :managed_by, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true, allow_nil: true }
  validates :ad_user_field_mapping_id, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true, allow_nil: true }
  validates :reports_user_ids, data_type: { rules: Array, allow_nil: true }, custom_length: { maximum: Cmdb::Discovery::Constants::PROBE_MAX_REPORTS_USERS, message: 'too_long' }, array: { custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true } }
  validates :send_error_report, data_type: { rules: Hash, allow_nil: true}, hash: { is_enabled: { data_type: { rules: 'Boolean' } } }
  validates :send_scan_report, data_type: { rules: Hash, allow_nil: true}, hash: { is_enabled: { data_type: { rules: 'Boolean' } }, reports_frequency: { custom_inclusion: { in: %w(daily weekly), allow_nil: true } }, report_at: { data_type: { rules: String, allow_nil: true } }, report_day: { custom_numericality: { only_integer: true, greater_than: -1, less_than: 7, force_allow_string: true, allow_nil: true } } }
  validates :send_inactive_report, data_type: { rules: Hash, allow_nil: true}, hash: { is_enabled: { data_type: { rules: 'Boolean' } }, report_days: { custom_numericality: { only_integer: true, greater_than: 0, less_than: 100, force_allow_string: true, allow_nil: true } } }
  validate :validate_reports_users_presence
  validate :validate_report_days_presence, if: -> { send_inactive_report.present? && send_inactive_report['is_enabled'] }
  validate :validate_scan_report_properties, if: -> { send_scan_report.present? && send_scan_report['is_enabled'] }

  private

  def any_report_enabled?
    (send_scan_report.present? && send_scan_report['is_enabled']) || (send_error_report.present? && send_error_report['is_enabled']) || (send_inactive_report.present? && send_inactive_report['is_enabled'])
  end

  def validate_reports_users_presence
    errors.add(:reports_user_ids, message: 'required') if reports_user_ids.blank? && any_report_enabled?
  end

  def validate_report_days_presence
    errors.add(:report_days, message: 'required') if send_inactive_report['report_days'].blank?
  end

  def validate_scan_report_properties
    send_scan_report['report_at'].blank? ? (errors.add(:report_at, message: 'required')) : validate_report_at
    errors.add(:reports_frequency, message: 'required') if send_scan_report['reports_frequency'].blank?
    errors.add(:report_day, message: 'required') if send_scan_report['reports_frequency'].eql?('weekly') && send_scan_report['report_day'].blank?
  end

  def validate_report_at
    hour, minutes = send_scan_report['report_at'].split(':').map(&:to_i)
    errors.add(:report_at, message: 'invalid_value') and return if hour.nil? || minutes.nil?
    errors.add(:report_at, message: 'invalid_value') unless hour <= 23 && hour >= 0 && minutes <= 59 && minutes >= 0
  end
end
