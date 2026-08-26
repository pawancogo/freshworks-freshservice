# frozen_string_literal: true

# Resolves Evalserv-style operand types (boolean, text, date, date_time, number, decimal) for
# {{...}} placeholders in catalog custom validation expressions, for Formserv validate requests.
#
# For +current_field+, +options[:field_details]+ may send +type: "custom_date_time"+ for both catalog
# date-only and date-time fields; +field_details[:options][:date_only]+ (true/false) selects +date+ vs +date_time+.
class EvalservOperandDataTypesBuilder
  include FormService::Formula::FieldConstants

  CURRENT_FIELD = ExpressionPlaceholderValidationService::CURRENT_FIELD_PLACEHOLDER

  EVALSERV_TYPES = %w[boolean text date date_time number decimal].freeze

  # Mirrors catalog_items: cost is decimal(10,2); estimated_delivery is alias_attribute to delivery_time (integer hours).
  DEFAULT_PLACEHOLDER_EVAL_TYPES = {
    'name' => 'text',
    'category_name' => 'text',
    'short_description' => 'text',
    'cost' => 'decimal',
    'estimated_delivery' => 'number'
  }.freeze

  CATALOG_FIELD_TYPE_TO_EVALSERV = {
    'custom_text' => 'text',
    'custom_paragraph' => 'text',
    'custom_url' => 'text',
    'custom_rich_text' => 'text',
    'custom_static_rich_text' => 'text',
    'custom_checkbox' => 'boolean',
    'custom_number' => 'number',
    'custom_big_number' => 'number',
    'custom_decimal' => 'decimal',
    'custom_dropdown' => 'text',
    'nested_field' => 'text',
    'custom_dependent' => 'text',
    'custom_multi_select_dropdown' => 'text',
    'custom_lookup_bigint' => 'number',
    'custom_multi_lookup' => 'text',
    'custom_attachment' => 'text',
    'custom_date' => 'date',
    'custom_date_time' => 'date_time'
  }.freeze

  DATE_LIKE_FIELD_TYPES = %w[custom_date custom_date_time].freeze

  def self.call(expr:, options:)
    new(expr: expr, options: options).call
  end

  def initialize(expr:, options:)
    @expr = expr.to_s
    # Shallow only: nested hashes (e.g. field_details.options) stay plain until we wrap them
    # in +type_for_current_field+ / +evalserv_date_type_from_declared_options+.
    @options = (options || {}).to_h.with_indifferent_access
  end

  def call
    types = {}
    operand_names.each do |name|
      type = resolve_type(name.strip)
      types[name] = type if type.present?
    end
    types
  end

  private

  def operand_names
    @expr.scan(OPERAND_EXTRACTION_REGEX).flatten.map(&:strip).uniq
  end

  def resolve_type(name)
    return nil if name.blank?
    return type_for_current_field if name == CURRENT_FIELD
    return DEFAULT_PLACEHOLDER_EVAL_TYPES[name] if DEFAULT_PLACEHOLDER_EVAL_TYPES.key?(name)

    field_type_from_catalog(name) if service_catalog? && module_id.present?
  end

  def service_catalog?
    @options[:module_name].to_s == 'service_catalog'
  end

  def module_id
    @options[:module_id]
  end

  def field_type_from_catalog(placeholder_name)
    field = fields_by_placeholder_name[placeholder_name]
    return nil unless field

    catalog_field_to_evalserv_type(field)
  end

  def fields_by_placeholder_name
    @fields_by_placeholder_name ||= build_fields_index
  end

  def build_fields_index
    item = Account.current.catalog_items.find_by(id: module_id)
    return {} unless item

    item.flat_fields.each_with_object({}) do |field, idx|
      next if field.deleted || field.archived?

      key = normalize_placeholder_base_name(field.name)
      idx[key] = field if key.present?
    end
  end

  def normalize_placeholder_base_name(name)
    return nil if name.blank?

    rindex = name.to_s.rindex(/_\d+\z/)
    rindex ? name.to_s[0...rindex] : name.to_s
  end

  def catalog_field_to_evalserv_type(field)
    ft = field.field_type.to_s
    if DATE_LIKE_FIELD_TYPES.include?(ft)
      FormService::Formula::Utils.resolve_date_output_type(field.field_options&.stringify_keys || {})
    else
      CATALOG_FIELD_TYPE_TO_EVALSERV[ft]
    end
  end

  def type_for_current_field
    fd = @options[:field_details]
    return nil if fd.blank?
    fd = fd.with_indifferent_access
    return type_from_field_details(fd[:type].to_s, fd[:options]) if fd[:type].present?
  end

  # Client sends type "custom_date_time" for both date-only and date-time catalog fields; use options.date_only
  # to choose Evalserv operand type. Legacy: type "custom_date" still maps to date.
  def type_from_field_details(catalog_type, declared_options = nil)
    return nil if catalog_type.blank?

    case catalog_type
    when 'custom_date_time'
      evalserv_date_type_from_declared_options(declared_options)
    when 'custom_date'
      CATALOG_FIELD_TYPE_TO_EVALSERV['custom_date']
    else
      map_declared_field_type(catalog_type.to_s)
    end
  end

  # date_only truthy => date; false / absent / "false" => date_time
  def evalserv_date_type_from_declared_options(options)
    ops = (options || {}).with_indifferent_access
    v = ops[:date_only]
    date_only = (v == true || v.to_s == 'true')
    date_only ? CATALOG_FIELD_TYPE_TO_EVALSERV['custom_date'] : CATALOG_FIELD_TYPE_TO_EVALSERV['custom_date_time']
  end

  # Types sent from the client for the field being edited (current_field) when using legacy field_type only.
  def map_declared_field_type(field_type)
    return nil if field_type.blank?

    s = field_type.to_s
    return s if EVALSERV_TYPES.include?(s)
    CATALOG_FIELD_TYPE_TO_EVALSERV[s]
  end
end
