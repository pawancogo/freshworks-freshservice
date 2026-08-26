# frozen_string_literal: true
class Helpdesk::TimeSheetFieldData < ApplicationRecord
  self.table_name = 'helpdesk_time_sheet_field_data'
  self.primary_key = :id

  belongs_to_account


  stores_field_data parent_id: 'time_sheet_id', parent_class: 'Helpdesk::TimeSheet', parent_name: 'time_sheet',
    form_id: 'time_sheet_form_id', form_class: 'Helpdesk::TimeSheetForm', form_name: 'time_sheet_form'

  column_names.grep(/cf_date.*/).each do |date_field|
    define_method "#{date_field}=" do |value|
      value = value.in_time_zone('UTC'.freeze).beginning_of_day.to_s if value.present? && Account.current.time_sheet_form.custom_date_only_fields[date_field]
      self[date_field.to_sym] = value
    end

    define_method date_field do
      value = self[date_field.to_sym]
      (value.present? && Account.current.time_sheet_form.custom_date_only_fields[date_field]) ? send(:read_attribute_before_type_cast, date_field) : value
    end
  end
end
