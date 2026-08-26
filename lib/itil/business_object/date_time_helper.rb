# frozen_string_literal: true

module Itil::BusinessObject::DateTimeHelper
  def to_utc_time(value, format)
    return value unless valid_time?(value)
    Time.zone.parse(value).utc().strftime(format)
  end

  def to_user_time(value, format)
    return value unless valid_time?(value)
    Time.zone.parse(value).strftime(format)
  end

  def to_account_utc_time(value, format)
    return value unless valid_time?(value)
    value.in_time_zone(Account.current.time_zone).utc().strftime(format)
  end

  def to_account_time(value, format)
    return value unless valid_time?(value)
    value.in_time_zone(Account.current.time_zone).strftime(format)
  end

  def valid_time?(value)
    value.present? && (Time.parse(value) rescue false)
  end

  def custom_date_time_zone(date, format)
    (date.strftime("%H:%M") == "00:00") ? date.strftime(format) : date.utc.strftime(format)
  end
end
