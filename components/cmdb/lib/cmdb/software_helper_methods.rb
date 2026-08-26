# frozen_string_literal: true
module Cmdb::SoftwareHelperMethods
  include Cmdb::CmdbHelper
  include Cmdb::Discovery::Constants
  def current_installations(machine)
    existing_app_ids = []
    current_installations_by_name = {}
    machine.application_installations.includes(:application).each do |app_ins|
      current_installations_by_name[app_ins.application.name.strip.downcase] = app_ins
      existing_app_ids << app_ins.application_id if app_ins.source == Cmdb::ApplicationInstallation::SOURCE[:discovery]
    end
    return current_installations_by_name , existing_app_ids
  end

  def sanitize_software_fields (sw_hash)
    sanitized_hash = {}
    sw_hash.each do |key, value|
      key = key.to_sym
      if value == '-' || value.blank?
        sanitized_hash[key] = nil
      elsif key == :softwareInstallDate
        sanitized_hash[key] = format_installation_date(value, SOFTWARE_INSTALLATION_DATE_FORMAT)
      elsif key == :softwareLocation
        sanitized_hash[key] = truncate_text(value)
      elsif key == :softwareVersion
        sanitized_hash[key] = sanitize_software_version(sw_hash[:softwareName], value)
      else
        sanitized_hash[key] = value
      end
    end
    sanitized_hash
  end

  def get_usage_data(login_dates_array, usage_data, id_hash)
    return usage_data unless login_dates_array.present?
    utc_date = current_utc_date
    invalid_date_present = false
    login_dates_array.each do |login_date|
      unless date_valid?(login_date)
        invalid_date_present = true
        next
      end
      date_diff = (utc_date - login_date.to_date).to_i
      usage_data = usage_data | ( 1 << date_diff )
    end
    Rails.logger.error("Received Invalid date format for #{id_hash[:item_name]}: #{id_hash[:item_id]}, account_id: #{id_hash[:account_id]}") if invalid_date_present
    usage_data
  end

  def current_utc_date
    Time.now.utc.iso8601.to_date
  end

  def date_valid?(date)
    DateTime.strptime(date, Software::ApplicationUserConstants::DEFAULT_USAGE_DATE_FORMAT)
    valid_date_range.cover?(date.to_date)
  rescue ArgumentError
    false
  end

  def sanitize_software_version(sw_name, version)
    sanitized_version = RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(version.strip).try(:gsub, '&amp;', '&'))
    if sanitized_version.length > Cmdb::Discovery::Constants::TEXT_FIELD_MAX_LENGTH
      sanitized_version = nil
      Rails.logger.info("Sanitized version of app '#{sw_name}' exceeded max length so setting empty value - Account_id: #{Account.current.id}")
    end
    sanitized_version
  end

  def valid_date_range
    (current_utc_date - Software::ApplicationUserConstants::DEFAULT_USAGE_DAYS)..current_utc_date
  end
end
