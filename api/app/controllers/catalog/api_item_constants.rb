# frozen_string_literal: true
module Catalog::ApiItemConstants
  REQUESTED_ITEMS_ARRAY_FIELDS = %w(child_items attachments).freeze
  REQUESTED_ITEMS_FIELDS = [:quantity, :email, :requested_for, :parent_ticket_id, :child_ticket_id, :description, custom_fields: {} ] | REQUESTED_ITEMS_ARRAY_FIELDS
  REQUESTED_CHILD_ITEMS_FIELDS = [:service_item_id, :quantity, custom_fields: {} ]
  PUBLIC_REQUESTED_ITEMS_FIELDS = (REQUESTED_ITEMS_FIELDS | %i(subject from_date to_date))

  PRIVATE_REQUESTED_ITEMS_FIELDS = %w(cc_emails cloud_attachments location_id from_date to_date avail_asset br_validation_excludes) | REQUESTED_ITEMS_FIELDS
  FIELD_TYPE_VS_DATATYPE = {
      custom_big_number: {data_type: { rules: Integer, allow_nil: true}},
      custom_text: {data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }},
      custom_paragraph: {data_type: { rules: String, allow_nil: true }},
      custom_dropdown: {data_type: { rules: String }, allow_nil: true, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }},
      custom_number: {custom_numericality: { only_integer: true, force_allow_string: true, allow_nil: true, greater_than: Cmdb::CmdbConstants::MIN_BIGINT_VAL, less_than: Cmdb::CmdbConstants::MAX_BIGINT_VAL }},
      custom_lookup_bigint: { custom_numericality: { only_integer: true, force_allow_string: true, allow_nil: true }},
      custom_checkbox: {data_type: { rules: 'Boolean', force_allow_string: true }},
      custom_date_time: {date_time: { allow_nil: true }},
      custom_date: {date_time: { allow_nil: true }},
      custom_decimal: { custom_numericality: { force_allow_string: true, allow_nil: true, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL }},
      nested_field: {data_type: { rules: String }, allow_nil: true, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }},
      custom_url: {data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, custom_format:{ with: ApiConstants::URL_REGEX, multiline: true, accepted: 'valid URL', allow_nil: true}},
      custom_multi_select_dropdown: { data_type: { rules: Array }, allow_nil: true },
      custom_multi_lookup: { data_type: { rules: Array }, allow_nil: true },
      custom_rich_text: { data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_RTE_LENGTH_TEXT, minimum: 1, message: :too_long_too_short }},
      custom_attachment: { data_type: { rules: Array }, allow_nil: true, array: { custom_numericality: { only_integer: true, force_allow_string: true, greater_than: 0 }}}
  }.freeze
  DEFAULT_BATCH_SIZE = 100

  WRAP_PARAMS = [exclude: [], format: [:json, :multipart_form]].freeze

  FIELD_TYPE_VS_DATATYPE_PUBLIC_API = {
    custom_attachment: {
      data_type: { rules: Array, allow_nil: true },
      array: { data_type: { rules: ApiConstants::UPLOADED_FILE_TYPE, allow_nil: false } }
    }
  }.freeze

  ALLOWED_CONTENT_TYPE_FOR_ACTION = {
    create: [:json, :multipart_form],
    update: [:json, :multipart_form]
  }.freeze
end
