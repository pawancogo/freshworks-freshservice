# frozen_string_literal: true
module Itil
  module EnrichRfcFormFields
  ALL_DEFAULT_FIELDS = %w(default_backout_plan default_change_impact default_change_plan default_change_reason default_change_type default_status default_description default_priority default_impact default_risk default_planned_start_date default_planned_end_date default_group default_agent default_department default_category default_change_window default_subject default_requester)
  EDITABLE_FIELDS = %w(default_backout_plan default_change_impact default_change_plan default_change_reason default_requester).freeze
  VIEWABLE_FIELDS = %w(default_change_type default_status default_description default_priority default_impact default_risk default_planned_start_date default_planned_end_date).freeze
  RESTRICTED_FIELDS = %w(default_group default_agent default_department default_category default_change_window).freeze
  REQUIRED_FIELDS = %w(default_subject).freeze
  CHANGE_TYPE_CHOICES = [{value: 'Minor', enabled: true, option_id: 1}, {value:'Standard', enabled: true, option_id: 2}, {value:'Major', enabled: true, option_id: 3}, {value: 'Emergency', enabled: true, option_id: 4}, {value: 'Retrospective', enabled: false, option_id: 5}, {value: 'Significant', enabled: false, option_id: 6}, {value: 'Pre-approved', enabled: false, option_id: 7}, {value: 'Normal', enabled: false, option_id: 8}]
  ALL_CHECKED_HASH = { visible_in_portal: true, editable_in_portal: true, required_in_portal: true }
  EDITABLE_HASH = { visible_in_portal: true, editable_in_portal: true, required_in_portal: false }
  VIEWABLE_HASH = { visible_in_portal: true, editable_in_portal: false, required_in_portal: false }
  RESTRICTED_HASH = { visible_in_portal: false, editable_in_portal: false, required_in_portal: false }

  def self.update_default_change_form_field
    change_fields = Itil::CustomFormField.where(type: ['Itil::ChangeAnalysisField', 'Itil::ChangeField'], field_type: ALL_DEFAULT_FIELDS)
    change_fields.each do |field|
      updated_field_options = get_field_options(field.field_type, field[:field_options])
      next if updated_field_options.blank?
      field.update_column(:field_options, updated_field_options.to_json)
    end
    Account.current.clear_change_fields_from_cache
    Account.current.clear_change_planning_fields_from_cache
  end

  def self.get_field_options_details(field_type, new_field_options, existing_field_options = {})
    field_options = JSON.parse(existing_field_options) rescue {} if existing_field_options.present?
    field_options ||= {}
    field_options['choices'] ||= CHANGE_TYPE_CHOICES if field_type == 'default_change_type'.freeze
    field_options['meta'] ||= {}
    field_options['meta'].merge!(new_field_options.deep_stringify_keys!)
    field_options
  end

  def self.get_field_options(field_type, field_options = {})
    if REQUIRED_FIELDS.include?(field_type)
      get_field_options_details(field_type, ALL_CHECKED_HASH, field_options)
    elsif EDITABLE_FIELDS.include?(field_type)
      get_field_options_details(field_type, EDITABLE_HASH, field_options)
    elsif VIEWABLE_FIELDS.include?(field_type)
      get_field_options_details(field_type, VIEWABLE_HASH, field_options)
    elsif RESTRICTED_FIELDS.include?(field_type)
      get_field_options_details(field_type, RESTRICTED_HASH, field_options)
    end
  end
  end
end
