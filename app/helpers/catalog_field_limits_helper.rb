# frozen_string_literal: true

module CatalogFieldLimitsHelper
  def calculate_catalog_item_field_limits(item)
    column_limits_map = build_column_limits_map

    # For new item creation (when item is nil), return max limits available
    return build_field_type_limits_with_usage([], column_limits_map) if item.nil? || !item.respond_to?(:flat_fields)

    all_fields = item.flat_fields.reject(&:deleted?)
    build_field_type_limits_with_usage(all_fields, column_limits_map)
  end

  private

  def build_column_limits_map
    return Catalog::Item::CUSTOM_DB_COLUMN_LIMITS unless Account.current.catalog_extra_fields?

    Catalog::Item::CUSTOM_DB_COLUMN_LIMITS.merge(Catalog::Item::CUSTOM_ADDITIONAL_DB_COLUMN_LIMITS) do |_key, base_limit, additional_limit|
      base_limit + additional_limit
    end
  end

  def build_field_type_limits_with_usage(all_fields, column_limits_map)
    column_usage_map = all_fields.each_with_object(Hash.new(0)) do |field, usage_map|
      db_column_type = get_catalog_field_db_column_type(field.field_type.to_sym)
      usage_map[db_column_type] += 1 if db_column_type
    end

    limits = Catalog::Item::EXTENDED_SUPPORTED_FIELDS.to_h do |field_type_symbol|
      [field_type_symbol.to_s, calculate_field_limit(field_type_symbol.to_s, all_fields, column_limits_map, column_usage_map)]
    end

    # Add formula field limit separately
    limits['custom_formula'] = calculate_formula_field_limit(all_fields)
    limits
  end

  def calculate_field_limit(field_type, all_fields, column_limits_map, column_usage_map)
    return calculate_static_rich_text_limit(field_type, all_fields) if field_type == Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT

    calculate_regular_field_limit(field_type.to_sym, column_limits_map, column_usage_map)
  end

  def calculate_static_rich_text_limit(field_type, all_fields)
    current_count = all_fields.count { |field| field.field_type == field_type }
    Catalog::ItemFormField::STATIC_RICH_TEXT_FIELD_LIMIT - current_count
  end

  def calculate_formula_field_limit(all_fields)
    current_count = all_fields.count(&:formula_field?)
    Catalog::ItemFormField::FORMULA_FIELD_LIMIT - current_count
  end

  def calculate_regular_field_limit(field_type_symbol, column_limits_map, column_usage_map)
    db_column_type = get_catalog_field_db_column_type(field_type_symbol)
    return 0 unless db_column_type

    max_limit = column_limits_map[db_column_type]
    return 0 unless max_limit

    total_column_usage = column_usage_map[db_column_type] || 0
    max_limit - total_column_usage
  end

  def get_catalog_field_db_column_type(field_type_symbol)
    Catalog::Item::CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES[field_type_symbol] ||
      CustomFields::Constants::CUSTOM_FIELD_PROPS[field_type_symbol]&.dig(:db_column_type)
  end
end
