# frozen_string_literal: true

class ExpressionPlaceholderValidationService
  include FormService::Formula::FieldConstants
  VALIDATION_CONTEXT_CUSTOM_VALIDATION = 'custom_validation'.freeze
  MAX_PLACEHOLDERS_LIMIT = 10
  CURRENT_FIELD_PLACEHOLDER = 'current_field'.freeze

  def self.call(expr:, options:)
    new(expr: expr, options: options).call
  end

  def initialize(expr:, options:)
    @expr = expr
    @options = (options || {}).symbolize_keys
    @errors = []
  end

  def call
    return build_response(success: true) unless hard_validation?

    validate_field_name_exists if should_validate_field_name?
    return build_response(success: false) if errors?

    validate_placeholders_against_module
    build_response(success: !errors?)
  end

  private

  def hard_validation?
    @options[:validation_type] == 'hard'
  end

  def field_name_to_validate
    @options[:validate_field_name]
  end

  def should_validate_field_name?
    field_name_to_validate.present?
  end

  def errors?
    @errors.any?
  end

  def build_response(success:)
    { success: success, errors: success ? [] : @errors }
  end

  def validation_context
    @options[:validation_context] || VALIDATION_CONTEXT_CUSTOM_VALIDATION
  end

  def unsupported_field_types
    validation_context.eql?(VALIDATION_CONTEXT_CUSTOM_VALIDATION) ? Catalog::ItemFormField::UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION : []
  end

  def validate_field_name_exists
    field_name = field_name_to_validate
    placeholders = extract_placeholders(@expr)
    return if placeholders.include?(field_name)

    @errors << {
      field: 'expr',
      message: I18n.t('catalog.category.item.custom_validation.required_field_missing'),
      code: 'required_field_missing',
      meta: {
        error_origin: 'internal'
      }
    }
  end

  # Validates placeholders against allowed placeholders for custom validation
  # Only default placeholders and eligible custom fields are allowed
  def validate_placeholders_against_module
    module_name = @options[:module_name]
    module_id = @options[:module_id]

    return if module_name.blank?

    # For now, only handle catalog_item module
    return unless module_name.to_s == 'service_catalog'

    placeholders = extract_placeholders(@expr)
    # Remove the field name being validated separately
    field_name = field_name_to_validate

    validate_placeholder_count_limit

    placeholders.reject! { |p| p == field_name || p == CURRENT_FIELD_PLACEHOLDER }

    return if placeholders.empty?

    # Validate placeholder count limit (based on total count, not unique)
    # Continue with existing validation only if count limit passes
    validate_catalog_item_placeholders(placeholders, module_id) unless errors?
  end

  def validate_placeholder_count_limit
    # Count all placeholders in the expression (including duplicates)
    placeholder_count = @expr.scan(OPERAND_EXTRACTION_REGEX).flatten.size

    return if placeholder_count <= MAX_PLACEHOLDERS_LIMIT

    @errors << {
      field: 'expr',
      message: I18n.t('catalog.category.item.custom_validation.max_placeholders_limit_exceeded', limit: MAX_PLACEHOLDERS_LIMIT),
      code: 'max_placeholders_limit_exceeded',
      meta: {
        error_origin: 'internal'
      }
    }
  end

  def validate_catalog_item_placeholders(placeholders, catalog_item_id)
    # If module_id is passed, check catalog item existence
    catalog_item = nil
    if catalog_item_id.present?
      catalog_item = Account.current.catalog_items.find_by(id: catalog_item_id)
      unless catalog_item
        @errors << {
          field: 'expr',
          message: I18n.t('catalog.category.item.custom_validation.catalog_item_not_found', catalog_item_id: catalog_item_id),
          code: 'catalog_item_not_found',
          meta: {
            error_origin: 'internal'
          }
        }
        return
      end
    end

    # Get allowed placeholder names
    # If catalog_item is nil: only default placeholders
    # If catalog_item is present: default + custom field placeholders
    allowed_placeholder_names = extract_allowed_placeholder_names(catalog_item)

    # Find invalid placeholders (placeholders that don't exist in allowed list)
    invalid_placeholders = placeholders.reject { |placeholder| allowed_placeholder_names.include?(placeholder) }

    # Create a single error message with all invalid placeholders
    return unless invalid_placeholders.any?

    formatted_placeholders = invalid_placeholders.map { |p| "{{#{p}}}" }.join(', ')
    @errors << {
      field: 'expr',
      message: I18n.t('catalog.category.item.custom_validation.invalid_placeholder', placeholder: formatted_placeholders),
      code: 'invalid_placeholder',
      meta: {
        error_origin: 'internal'
      }
    }
  end

  def extract_allowed_placeholder_names(catalog_item)
    default_placeholders = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('custom_validation_default_placeholders')
    allowed_names = extract_placeholder_names_from_array(default_placeholders)

    allowed_names.concat(extract_custom_field_placeholders(catalog_item)) if catalog_item.present? && !catalog_item.new_record?

    allowed_names.uniq
  end

  def extract_custom_field_placeholders(catalog_item)
    placeholders = []
    catalog_item.custom_validation_placeholder_eligible_fields.each do |custom_field|
      placeholders << extract_placeholder_name_from_field(custom_field)
      placeholders.concat(extract_nested_field_placeholders(custom_field))
      placeholders.concat(extract_section_field_placeholders(custom_field))
    end
    placeholders.compact
  end

  def extract_nested_field_placeholders(custom_field)
    return [] unless custom_field.dependent?

    custom_field.nested_fields.map { |nested_field| extract_placeholder_name_from_field(nested_field) }
  end

  def extract_section_field_placeholders(custom_field)
    return [] unless custom_field.has_section?

    custom_field.sec_fields.filter_map do |fld|
      next if Catalog::ItemFormField::UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION.include?(fld.field_type) || fld.formula_field?

      extract_placeholder_name_from_field(fld)
    end
  end

  def extract_placeholder_name_from_field(field)
    return nil unless field.name

    # Strip item_id/item_field_id/account_id prefix
    rindex = field.name.rindex(/_\d+\z/)
    name = rindex ? field.name[0...rindex] : field.name
    name
  end

  def extract_placeholder_names_from_array(placeholder_array)
    # Extract placeholder names from array format: [['{{name}}', 'Label', '', 'id'], ...]
    # Also handle nested placeholders: [['{{name}}', 'Label', '', 'id', { nested: [...] }], ...]
    placeholder_array.flat_map do |placeholder|
      names = []
      # First element is the placeholder with curly braces: '{{name}}'
      if placeholder.is_a?(Array) && placeholder[0].is_a?(String)
        # Extract name without curly braces
        name = placeholder[0].gsub(STRIP_PLACEHOLDER_BRACES_REGEX, '')
        names << name if name.present?

        # Handle nested placeholders (5th element is a hash with :nested key)
        if placeholder[4].is_a?(Hash) && placeholder[4][:nested].is_a?(Array)
          nested_names = extract_placeholder_names_from_array(placeholder[4][:nested])
          names.concat(nested_names)
        end
      end
      names
    end.compact.uniq
  end

  def extract_placeholders(expression)
    # Extract placeholders without curly braces: ["custom_text_field", "current_field"]
    expression.scan(OPERAND_EXTRACTION_REGEX).flatten.uniq
  end
end
