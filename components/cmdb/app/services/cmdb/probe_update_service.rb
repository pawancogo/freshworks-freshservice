# frozen_string_literal: true
class Cmdb::ProbeUpdateService < ApplicationService
  def initialize(args = {})
    @item = args[:item]
    @payload = args[:payload]
  end

  def call
    @payload.permit(*allowed_fields)
    update_props = probe_update_properties
    valid_update? ? @item.update(update_props) : false
  rescue => e
    Rails.logger.error "Probe properties update failed for account: #{Account.current.id}, probe ID: #{ @item.id }; Error: #{ e.message }, trace: #{ e.backtrace.first }" and nil
  end

  private

  def probe_update_properties
    update_props = @payload.select { |key, _val| probe_basic_fields.include?(key) }
    report_props = @payload.select { |key, _val| probe_report_field_keys.include?(key) }
    probe_report_properties(update_props, report_props)
  end

  def probe_report_properties(update_props, report_props)
    # report_props format: { 'reports_user_ids' => [12,24], 'send_scan_report' => {'is_enabled' => true, 'report_frequency' => 'daily', 'report_at' => '15:00' } ... }
    update_props['reports_configuration'] = (report_props.blank? ? nil : HashWithIndifferentAccess.new(report_props))
    update_props
  end

  def probe_basic_fields
    %w(location_id managed_by ad_user_field_mapping_id)
  end

  def probe_report_field_keys
    %w(send_scan_report send_error_report send_inactive_report reports_user_ids)
  end

  def allowed_fields
    probe_basic_fields | [{ 'send_error_report' => ['is_enabled'] }, { 'send_inactive_report' => ['is_enabled', 'report_days'] }, { 'send_scan_report' => ['is_enabled', 'report_at', 'report_day', 'reports_frequency'] }, { 'reports_user_ids' => [] }, 'reports_user_ids']
  end

  def valid_update?
    validate_properties(Cmdb::ProbeValidation.new(@payload))
    validate_properties(Cmdb::ProbeDelegator.new(@payload)) if @item.errors.blank?
    @item.errors.blank?
  end

  def validate_properties(validation_obj)
    validation_obj.errors.each do |error|
      @item.errors.add(error.attribute, error.type, **error.options)
    end unless validation_obj.valid?
  end
end
