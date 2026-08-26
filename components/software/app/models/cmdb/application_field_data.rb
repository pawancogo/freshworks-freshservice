# frozen_string_literal: true
class Cmdb::ApplicationFieldData < ApplicationRecord
  self.table_name = 'cmdb_application_field_data'
  self.primary_key = :id

  belongs_to_account

  stores_field_data parent_id: 'application_id', parent_class: 'Cmdb::Application', parent_name: 'application',
    form_id: 'application_form_id', form_class: 'ServiceForm', form_name: 'application_form'
end
