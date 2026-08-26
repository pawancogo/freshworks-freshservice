# frozen_string_literal: false
# rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber

class DocumentTemplateForm < ApplicationRecord
  self.primary_key = :id
  belongs_to_account
  belongs_to :template, inverse_of: :form, class_name: 'DocumentTemplate'

  CUSTOM_DB_COLUMNS = {
    varchar_255:               { column_name: 'cf_str',         column_limits: 0 },
    varchar_255_dropdown:      { column_name: 'cf_dropdown',    column_limits: 0 },
    tiny_int_1:                { column_name: 'cf_boolean',     column_limits: 0 },
    text:                      { column_name: 'cf_text',        column_limits: 0 },
    date_time:                 { column_name: 'cf_date',        column_limits: 0 },
    integer_11:                { column_name: 'cf_int',         column_limits: 0 },
    decimal:                   { column_name: 'cf_decimal',     column_limits: 0 },
    text_msf:                  { column_name: 'cf_msf',         column_limits: 0 },
    bigint_lookup:             { column_name: 'cf_lookup',      column_limits: 0 },
  }.freeze

  CUSTOM_BLOB_DB_COLUMNS = {
    varchar_255:               [{ column_name: 'cf_str',      start_index: 1, column_limits: 100 }],
    varchar_255_dropdown:      [{ column_name: 'cf_dropdown', start_index: 1, column_limits: 15  }],
    tiny_int_1:                [{ column_name: 'cf_boolean',  start_index: 1, column_limits: 15  }],
    text:                      [{ column_name: 'cf_text',     start_index: 1, column_limits: 15  }],
    date_time:                 [{ column_name: 'cf_date',     start_index: 1, column_limits: 30  }],
    integer_11:                [{ column_name: 'cf_int',      start_index: 1, column_limits: 15  }],
    decimal:                   [{ column_name: 'cf_decimal',  start_index: 1, column_limits: 15  }],
    text_msf:                  [{ column_name: 'cf_msf',      start_index: 1, column_limits: 15  }],
    bigint_lookup:             [{ column_name: 'cf_lookup',   start_index: 1, column_limits: 15  }],
  }.freeze

  CUSTOM_FIELDS_SUPPORTED = %i[
    text
    dropdown
    checkbox
    paragraph
    date_time
    number
    decimal
    multi_select_dropdown
    lookup
  ].freeze

  FORM_OPTIONS = { unique_attributes: 'name, label' }.freeze

  # Field_token  Column_type  Field_type_key  evalserv_field_type
  # lib/formserv/constants.rb
  # --
  # custom types are added to limit usage based on fields
  # added custom field types - lookup
  # added custom data types - varchar_255_dropdown, text_msf, bigint_lookup
  CUSTOM_FIELD_TYPES = [
    [:text,                   :varchar_255,           1,   'text'],
    [:dropdown,               :varchar_255_dropdown,  2,   'text'],
    [:checkbox,               :tiny_int_1,            5,   'boolean'],
    [:paragraph,              :text,                  6,   'text'],
    [:date_time,              :date_time,             7,   'date_time'],
    [:number,                 :integer_11,            8,   'number'],
    [:decimal,                :decimal,               13,  'decimal'],
    [:multi_select_dropdown,  :text_msf,              18,  nil],
    [:lookup,                 :bigint_lookup,         20,  nil],
  ].freeze

  TYPE_TO_NAME = DocumentTemplateForm::CUSTOM_FIELD_TYPES.map { |a| [a[2], a[0]] }.to_h.freeze
  NAME_TO_TYPE = TYPE_TO_NAME.invert.with_indifferent_access.freeze

  # Field type constants
  LOOKUP_FIELD_TYPE = TYPE_TO_NAME[20].freeze # :lookup
  DROPDOWN_FIELD_TYPE = TYPE_TO_NAME[2].freeze # :dropdown

  # Mapping from Catalog::Item field types (without 'custom_' prefix) to DocumentTemplateForm field types
  FIELD_TYPE_MAPPING = {
    'date' => 'date_time',
    'date_time' => 'date_time',
    'integer' => 'number',
    'big_number' => 'number',
    'rich_text' => 'paragraph',
    'static_rich_text' => 'paragraph',
    'url' => 'text',
    'attachment' => 'text',
    'lookup_bigint' => 'lookup'
  }.freeze

  LOOKUP_CHOICES_LINK = '/lookup_choices'
  CHOICE_FIELD_TYPES = %w[dropdown multi_select_dropdown].freeze

  acts_as_form field_class: 'DocumentTemplateForm::Field',
               form_id: 'template_form_id',
               custom_field_types: DocumentTemplateForm::CUSTOM_FIELD_TYPES

  def self.cf_string_fields
    config = DocumentTemplateForm::CUSTOM_BLOB_DB_COLUMNS[:varchar_255].first
    (config[:start_index]..config[:column_limits]).map { |i| "#{config[:column_name]}#{i.to_s.rjust(2, '0')}" }
  end

  def self.cf_text_fields
    config = DocumentTemplateForm::CUSTOM_BLOB_DB_COLUMNS[:text].first
    (config[:start_index]..config[:column_limits]).map { |i| "#{config[:column_name]}#{i.to_s.rjust(2, '0')}" }
  end

  def lookup_fields
    fields.select(&:lookup_field?)
  end

  def column_name(field_name)
    fields.find { |f| f.name == field_name }&.column_name
  end
end
# rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
