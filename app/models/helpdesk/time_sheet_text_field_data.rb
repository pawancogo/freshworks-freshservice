# frozen_string_literal: true
class Helpdesk::TimeSheetTextFieldData < ApplicationRecord
  self.table_name = 'helpdesk_time_sheet_text_field_data'
  self.primary_key = :id
  belongs_to_account


  BLOB_COLUMNS = {
    blob: { limit: 25, column_name: 'cf_blob', start_index: 1 }
  }.freeze

  def blob
    read_attribute(:blob) || {}
  end

  stores_field_data parent_id: 'time_sheet_id', parent_class: 'Helpdesk::TimeSheet', parent_name: 'time_sheet',
    form_id: 'time_sheet_form_id', form_class: 'Helpdesk::TimeSheetForm', form_name: 'time_sheet_form'
end
