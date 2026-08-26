# frozen_string_literal: true
class Itil::VendorForm < ApplicationRecord
  # Uncomment below when using FormService::CustomFieldConfig
  # include FormService::CustomFieldConfig
  include ::UtilityConcerns::CentralService
  include ::FormFieldConcerns::FormConfiguration

  after_commit :clear_custom_fields_cache

  self.primary_key = :id
  self.table_name = "itil_vendor_forms"
  belongs_to_account

  # Uncomment below class method (formserv_configs) mentioned below.
  # formserv_configs form: :vendor

  central_publishable central_target: :vendor_form, formserv: true

  # Can remove the below constants when we start using FormService::CustomFieldConfig
  CUSTOM_DB_COLUMNS = {
    varchar_255: { column_name: 'cf_blob',     column_limits: 0 },
    integer_11:  { column_name: 'cf_number',   column_limits: 20 },
    text:        { column_name: 'cf_blob',     column_limits: 0 },
    bigint:      { column_name: 'cf_bigint',   column_limits: 20 },
    decimal:     { column_name: 'cf_decimal',  column_limits: 10 },
    date:        { column_name: 'cf_date',     column_limits: 10 },
    tiny_int_1:  { column_name: 'cf_boolean',  column_limits: 10 }
  }.freeze

  CUSTOM_FIELDS_SUPPORTED = [
    :custom_text,
    :custom_paragraph,
    :custom_phone_number,
    :custom_big_number,
    :custom_dropdown,
    :custom_checkbox,
    :custom_decimal,
    :custom_url,
    :custom_date
  ].freeze

  CUSTOM_BLOB_DB_COLUMNS = {
    varchar_255: [{ column_name: 'cf_blob', start_index: 1 , column_limits: 50 }],
    text: [{ column_name: 'cf_blob', start_index: 51 , column_limits: 10 }]
  }.freeze

  FS_CUSTOM_LEGACY_FIELD_TYPES = [
    [:custom_text,            :varchar_255,  1001, 'text'],
    [:custom_dropdown,        :integer_11,   1003, 'number'],
    ServiceFormField::LEGACY_FIELD_TYPES[1],
    [:custom_checkbox,        :tiny_int_1,   1006, 'boolean'],
    [:custom_paragraph,       :text,         1008, 'text'],
    [:custom_date,            :date,         1018,  nil],
    [:custom_url,             :varchar_255,  1009,  nil],
    [:custom_decimal,         :decimal,      1010, 'decimal'],
    [:custom_big_number,      :bigint,       1021,  nil]
  ].freeze

  CUSTOM_METADATA_VALUES = {}

  FORM_OPTIONS = {
    unique_attributes: 'name, label'
  }.freeze

  acts_as_form field_class: 'Itil::VendorFormField',
    form_id: 'vendor_form_id',
    legacy_field_types_support: true,
    custom_legacy_field_types: FS_CUSTOM_LEGACY_FIELD_TYPES

  include ::Formserv::FormFieldCentralMethods

    def custom_fields
      active_fields.select { |cf| cf.custom? }
    end

    def name_mapping
      custom_fields.each_with_object({}) do |cf, hsh|
        hsh[cf.column_name] = cf.name
      end
    end

    def find_field_by_column_name(col_name)
      fields.select { |cf| cf.column_name == col_name }
    end

  def custom_dropdown_fields
    custom_fields.select { |cf| cf.field_type == :custom_dropdown }
  end

    private

    def config_field_module_type
      :VendorFieldConfiguration
    end

    def clear_custom_fields_cache
      account.clear_vendor_custom_fields_from_cache
    end
end
