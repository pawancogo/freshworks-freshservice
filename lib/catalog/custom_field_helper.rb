# frozen_string_literal: true
module Catalog
  module CustomFieldHelper
    include FormService::Attachment::Utils
    include FormService::Formula::Utils
    include FormService::Formula::FieldConstants
    include Catalog::PlaceholderValidation

    private

    def section_field?(field)
      field['fields'].present? && field.dig('field_options', 'isSection') == 'true'
    end

    def field_invalid?(field)
      # Skip validations for the fields that are not currently supported (eg. rte_fields feature disabled)
      if rich_text_field?(field) && !rich_text_field_supported?
        return false if skip_validation_for_downgraded_rte?(field)
        handle_item_errors(:rte_field_unarchive_blocked) and return true if field.dig('field_options', 'archived').to_s == 'false'
      end
      if creating_field_with_invalid_type?(field) || field_feature_unsupported?(field)
        handle_item_errors(:invalid_field_type)
        return true
      end
      if modified_archived_field?(field)
        handle_item_errors(:modified_archived_field)
        return true
      end

      # Formula field validation
      return true if field.dig('action') != 'delete' && field.dig('field_options', 'formula') == 'true' && formula_field_invalid?(field)

      # Field reference validation (for archive and delete operations on supported field types)
      # Only check fields that can be referenced in formulas (text, decimal, checkbox, date, date_time)

      if validate_field_reference_in_formula?(field)
        handle_item_errors({
                             type: :field_referenced_in_formula,
                             params: { field_name: field['label'] }
                           })
        return true
      end

      validator = pre_population_validator(field)
      unless validator.valid?
        handle_item_errors(validator.error)
        return true
      end
      unless field_being_deleted?(field)
        if invalid_max_attachment_limit?(field, Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN, Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX)
          handle_item_errors(:invalid_max_attachment_limit)
          return true
        end
        invalid_types = get_invalid_file_types(field)
        if invalid_types.present?
          field_label = field['label'].presence || ''
          handle_item_errors({
            type: :attachment_field_invalid_file_types,
            params: { field_label: field_label }
          })
          return true
        end
      end

      process_custom_validations_for_field(field)
    end

    def process_custom_validations_for_field(field)
      return false unless Account.current.service_catalog_custom_validation?
      field_archived_or_deleted = field_being_archived?(field) || field_being_deleted?(field)
      return true if handle_field_deletion_with_custom_validation(field, field_archived_or_deleted)
      # Skip placeholder validation for deleted/archived fields
      unless field_archived_or_deleted
        return true if form_update? && field_validation_enabled?(field) && invalid_custom_validation_placeholders?(field)
        return true if field_validation_enabled?(field) && custom_validation_field_invalid?(field)
      end

      false
    end

    def handle_field_deletion_with_custom_validation(field, field_removed = false)
      return false unless field_removed && !field['derived']
      fields_referencing = field_referenced_in_custom_validation(field)
      return false if fields_referencing.blank?

      formatted_list, remaining_count = format_referenced_fields(fields_referencing)
      error_type = remaining_count.positive? ? :validation_constraint_references_fields_with_count : :validation_constraint_references_fields
      params_hash = {
        deleted_field_name: field['label'],
        referenced_fields: formatted_list,
        count: fields_referencing.size
      }
      params_hash[:remaining_count] = remaining_count if remaining_count.positive?
      handle_item_errors({
        type: error_type,
        params: params_hash
      })
      true
    end

    def skip_validation_for_downgraded_rte?(field)
      # Return true to trigger the 'return false' (skip) in field_invalid?
      (field.dig('field_options', 'archived').to_s == 'true')
    end

    def validate_field_reference_in_formula?(field)
      (field_being_archived?(field) || field_being_deleted?(field)) &&
        formula_operand_supported_field_type?(field) &&
        field_referenced_in_formula?(field)
    end

    # creating_field_with_invalid_type? comes from FormService::Formula::Utils (uses valid_field_types -> Catalog::ItemFormField::VALID_FIELD_TYPES)

    def modified_archived_field?(field)
      options = field['field_options'] || {}
      archived_flag = (options['archived'] == true) || (options['archived'] == 'true')
      return false unless archived_flag

      return false unless @modified_field_ids.any? { |mf| mf[:id] == field['id'] }

      existing_field = @item.find_field_by(:id, field['id'])
      existing_field&.archived? || false
    end

    def pre_population_validator(field)
      prepop_value = field.dig('field_options', 'prepopulation_value')
      field_type = field['type']
      ReferenceForm::PrepopulationFieldTypeValidator.new(prepop_value, field_type)
    end

    # Custom validation field validation methods
    def custom_validation_field_invalid?(field)
      validator = custom_validation_field_validator(field)
      return if validator.valid?

      handle_item_errors(validator.error)
      true
    end

    def custom_validation_field_validator(field)
      Catalog::CustomValidationFieldValidator.new(field)
    end

    # Check if field type can be used as formula operand
    # field['type'] contains numeric code from LEGACY_FIELD_TYPE_KEYS_BY_TOKEN
    # Note: Multi-select fields are supported - their values are converted to comma-separated strings
    def formula_operand_supported_field_type?(field)
      return operand_supported_field_type?(field) unless private_api?

      !(
        formula_field?(field) ||
          content_field?(field) ||
          rich_text_field?(field) ||
          attachment_field?(field)
      )
    end

    def operand_supported_field_type?(field)
      field_type = field[:field_type] || field['field_type']
      unsupported_types = [
        Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT,
        FormService::Constants::CUSTOM_RICH_TEXT_FIELD_TYPE,
        FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE
      ]
      !(formula_field?(field) || unsupported_types.include?(field_type))
    end

    def invalid_custom_validation_placeholders?(field)
      # Skip placeholder validation for regex; constraint format differs and we don't want "current field missing" errors
      return false if field.dig('field_options', 'validation_type') == 'regex'

      expr = field.dig('field_options', 'validation_constraint')
      result = validate_service_catalog_placeholders(
        expr: expr,
        catalog_item_id: @item.id,
        validate_field_name: (field.dig('action') == 'create') ? ExpressionPlaceholderValidationService::CURRENT_FIELD_PLACEHOLDER : trim_account_id_suffix(field['name'])
      )
      return false if result[:success]

      handle_item_errors({
        type: :custom_validation_invalid_placeholders,
        params: { field_name: field['label'] }
      })
      true
    end

    def field_referenced_in_custom_validation(field)
      return [] if @custom_validation_field_reference_hash.blank?
      fields_referenced = []
      @custom_validation_field_reference_hash.each do |field_name, referenced_fields|
        fields_referenced << field_name if referenced_fields.include?(trim_account_id_suffix(field['name']))
      end
      fields_referenced
    end

    def trim_account_id_suffix(field_name)
      suffix = "_#{Account.current.id}"
      field_name.end_with?(suffix) ? field_name.chomp(suffix) : field_name
    end

    def extract_field_names_from_validation_constraint(field)
      validation_constraint = field.dig('field_options', :validation_constraint)

      validation_constraint
        .scan(FormService::Formula::FieldConstants::OPERAND_EXTRACTION_REGEX)
        .flatten
        .map(&:strip)
        .reject(&:blank?)
    end

    def format_referenced_fields(fields)
      visible = fields.take(3)
      remaining = [fields.size - 3, 0].max
      formatted = (remaining.positive? || visible.one?) ? visible.join(', ') : "#{visible[0..-2].join(', ')} and #{visible.last}"
      [formatted, remaining]
    end
  end
end
