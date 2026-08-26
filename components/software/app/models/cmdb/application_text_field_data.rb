# frozen_string_literal: true
class Cmdb::ApplicationTextFieldData < ApplicationRecord
  self.table_name = 'cmdb_application_text_field_data'
  self.primary_key = :id
  belongs_to_account

  BLOB_COLUMNS = {
    blob: { limit: 60, column_name: 'cf_blob', start_index: 1 }
  }.freeze

  serialize :blob

  stores_field_data parent_id: 'application_id', parent_class: 'Cmdb::Application', parent_name: 'application',
    form_id: 'application_form_id', form_class: 'Cmdb::ApplicationForm', form_name: 'application_form'
end
