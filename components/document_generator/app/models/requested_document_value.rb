# frozen_string_literal: false

class RequestedDocumentValue < ApplicationRecord
  self.primary_key = :id

  belongs_to_account
  belongs_to :requested_document, class_name: 'Catalog::RequestedDocument'

  attribute :cf_str, :json, default: {}
  attribute :cf_text, :json, default: {}
  attribute :cf_int, :json, default: {}
  attribute :cf_decimal, :json, default: {}
  attribute :cf_date, :json, default: {}
  attribute :cf_boolean, :json, default: {}
  attribute :cf_lookup, :json, default: {}
  attribute :cf_dropdown, :json, default: {}
  attribute :cf_msf, :json, default: {}

  BLOB_COLUMNS = {
    cf_str:      { limit: 100, column_name: 'cf_str',     start_index: 1 },
    cf_dropdown: { limit: 15, column_name: 'cf_dropdown', start_index: 1 },
    cf_boolean:  { limit: 15, column_name: 'cf_boolean',  start_index: 1 },
    cf_text:     { limit: 15, column_name: 'cf_text',     start_index: 1 },
    cf_date:     { limit: 30, column_name: 'cf_date',     start_index: 1 },
    cf_int:      { limit: 15, column_name: 'cf_int',      start_index: 1 },
    cf_decimal:  { limit: 15, column_name: 'cf_decimal',  start_index: 1 },
    cf_msf:      { limit: 15, column_name: 'cf_msf',      start_index: 1 },
    cf_lookup:   { limit: 15, column_name: 'cf_lookup',   start_index: 1 },
  }.freeze

  stores_field_data parent_id: 'requested_document_id', parent_class: 'Catalog::RequestedDocument', parent_name: 'requested_document',
                    form_id: 'template_form_id', form_class: 'DocumentTemplateForm', form_name: 'document_template_form'
end
