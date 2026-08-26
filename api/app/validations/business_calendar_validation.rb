# frozen_string_literal: true
class BusinessCalendarValidation < ApiValidation
  attr_reader :name, :description, :time_zone, :holiday_data, :business_time_data, :working_hours, :weekdays, :fullweek

  validates :name, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
  validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
  validates :working_hours, data_type: { rules: Hash }, custom_length: { maximum: BusinessCalendarConstants::MAX_DAYS }, required: true
  validates :weekdays, data_type: { rules: Array }, custom_length: { maximum: BusinessCalendarConstants::MAX_DAYS }, required: true
  validates :fullweek, data_type: { rules: 'Boolean', force_allow_string: true }
  validates :time_zone, data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: ActiveSupport::TimeZone::MAPPING.keys }, required: true
  validates :business_time_data, data_type: { rules: Hash, allow_nil: false }
  validates :holiday_data, data_type: { rules: Array, allow_nil: false }, array: {
    data_type: { rules: Array, allow_nil: false, required: true }, custom_length: { minimum: 2, maximum: 2 },
    array: { data_type: { rules: String, allow_nil: false, required: true } }, array_member: { target: { 0 => :valid_date?, 1 => { custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long } } } }
  }

  def initialize(request_params, item = nil, allow_string_param = nil)
    self.skip_hash_params_for_parameters = ['working_hours']
    super
  end

  def valid_date?(attribute, nested_field, value)
    date = value.split(' ')
    error_obj = { message: :invalid_holiday_date, code: :invalid_value, nested_field: nested_field }
    errors.add(attribute, **error_obj) if !Date::ABBR_MONTHNAMES.compact.include?(date[0]) || !date[1].match?(/^(?:0[1-9]|[12]\d|3[01])$/)
  end
end
