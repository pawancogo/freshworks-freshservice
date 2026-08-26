# frozen_string_literal: true
class Cmdb::ApplicationUserAdditionalData < ApplicationRecord
  include SanitizeSerializeValues

  self.table_name = 'cmdb_application_user_additional_data'
  self.primary_key = :id

  belongs_to_account

  belongs_to :application_user, class_name: 'Cmdb::ApplicationUser'
  delegate :application, to: :application_user
  handle_record_not_unique(index: 'index_on_account_id_and_application_user_id', message: {
    base: [message: I18n.t('cmdb.applications.errors.application_user_additional_data_present'), code: :application_user_additional_data_present ]
  })

  # JSON columns implement serialize natively, so no need to do serialization

  TEXT_ATTRIBUTES = [:usage, :last_sync_date]

  before_save :add_filter_key, if: :direct_integration?

  before_save :update_usage_column_data

  TEXT_ATTRIBUTES.each do |attr|
    define_method("#{attr}") do
      data["#{attr}"]
    end
  end

  def usage=(attrs)
    return unless attrs.is_a?(Array)
    attrs.each do |hs|
      hs[:key] = RailsFullSanitizer.sanitize(hs[:key])
      hs[:metric] = RailsFullSanitizer.sanitize(hs[:metric])
      next unless hs[:value].is_a?(Array)
      sanitize_value(hs[:value])
    end
    self[:data] ||= {}
    self[:data][:usage] = attrs
  end

  # Store the data in the dynamic columns for SaaS applications
  def update_usage_column_data
    usage_data = self[:data]&.deep_symbolize_keys || {}
    attrs = usage_data[:usage] || []
    app_columns = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMNS_BY_APP_NAME[application.lookup_name]&.deep_symbolize_keys
    return if app_columns.blank?
    attrs.each do |hs|
      column_mapping = app_columns[hs[:key].gsub(' ', '_').downcase.to_sym]
      column_mapping.nil? && (Rails.logger.warn "Warning: No column mapping found for key: #{hs[:key]}"; next)
      column_name = column_mapping[:column_name]
      self[column_name] = get_dynamic_column_value(column_mapping, hs)
    end
  end

  def get_dynamic_column_value(column_mapping, data)
    column_name = column_mapping[:column_name]&.[](0..-3)
    value = nil
    case column_name
    when 'df_string_'
      value = data[:value].first
    when 'df_string_array_'
      value ||= {}
      value[:data] = data[:value]
    when 'df_bigint_', 'df_integer_'
      value = (column_mapping.dig(:metric, :type) == 'storage') ? convert_to_base_unit(column_mapping[:metric], data[:value]) : data[:value]
    end
    value
  end

  def convert_to_base_unit(metric, data)
    data.send(metric[:source_unit])
  end

  def last_sync_date=(value)
    self[:data] ||= {}
    self[:data][:last_sync_date] = value
  end

  def add_filter_key
    # This method adds a separate key within the JSON to make it queryable for filtering users with App specific fields defined at Software::ApplicationUserConstants::FILTER_KEYS_BY_KEY_NAME
    data.try(:[], :usage).each do |hash|
      data[Software::ApplicationUserConstants::FILTER_KEYS_BY_KEY_NAME[hash[:key]]] = hash[:value] if Software::ApplicationUserConstants::FILTER_KEYS_BY_KEY_NAME.key?(hash[:key])
    end
  end

  private

  def direct_integration?
    Software::ApplicationUserConstants::DI_USAGE_APPS.include?(application.lookup_name)
  end
end
