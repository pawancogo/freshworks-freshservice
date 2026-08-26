class ServiceForm < ApplicationRecord
  include ::Formserv::Form
  include LookupFields::Constants

  self.primary_key = :id
  serialize :form_data

  CUSTOM_DB_COLUMNS = {
      varchar_255: { column_name: 'cf_str',      column_limits: 150 },
      integer_11:  { column_name: 'cf_int',      column_limits: 60 },
      date_time:   { column_name: 'cf_date',     column_limits: 30 },
      tiny_int_1:  { column_name: 'cf_boolean',  column_limits: 30 },
      text:        { column_name: 'cf_text',     column_limits: 30 },
      decimal:     { column_name: 'cf_decimal',  column_limits: 30 },
      bigint:      { column_name: 'cf_bigint',   column_limits: 30 },
      lf_bigint:   { column_name: 'lf_bigint_',  column_limits: 30}
  }.freeze

  CUSTOM_FIELDS_SUPPORTED = [
      :custom_text,
      :custom_dropdown,
      :custom_email,
      :custom_checkbox,
      :custom_paragraph,
      :custom_date_time,
      :custom_number,
      :custom_decimal,
      :custom_big_number,
      :custom_url,
      :custom_lookup_bigint,
      :custom_static_rich_text,
      :custom_attachment
  ].freeze

  acts_as_form field_class: 'ServiceFormField',
               form_id: 'service_form_id',
               legacy_field_types_support: true

  include LookupFields::LegacyConstants

  LOOKUP_FIELD_KEYS = [
    LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
    LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup]
  ].freeze

  def active_custom_fields
    active_fields.select { |cf| cf.custom? }
  end

  def custom_field_names
    active_custom_fields.map(&:name)
  end

  # update active column
  def update_active(value)
    update_columns(active: value)
  end

  def custom_non_dropdown_fields
    custom_fields.select { |cf| cf.field_type != :custom_dropdown }
  end

  def custom_dropdown_fields
    custom_fields.select { |cf| cf.field_type == :custom_dropdown }
  end
end
