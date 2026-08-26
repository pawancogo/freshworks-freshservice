# frozen_string_literal: true

module Itil
  # Validates fields params from the Task fields API.
  # Sanitization is done in Task::ItTaskFieldsConcern#sanitize_params.
  # Reuses FormService::Formula::Utils, FieldValidator (via ValidationHelpers).
  class ItTaskFieldsValidation
    include FormService::Formula::Utils
    include FormService::Formula::FieldConstants
    include FormService::Attachment::Utils

    attr_reader :fields, :task_form, :action, :errors

    def initialize(params, task_form, cname:)
      @params = params
      @task_form = task_form
      @cname = cname.to_s
      @fields = parsed_fields_from_params
      @errors = []
    end

    def valid?(action = 'update')
      @action = action.to_s
      validate_fields
      errors.empty?
    end

    private

    def parsed_fields_from_params
      raw = @params[@cname]
      return [] if raw.blank?

      raw.is_a?(String) ? JSON.parse(raw) : raw
    rescue JSON::ParserError => e
      Rails.logger.error("Failed to parse task fields JSON: #{e.message}")
      []
    end

    def validate_fields
      @item = task_form
      @formula_referenced_field_names = formula_referenced_field_names if formula_or_attachment_field_supported?

      fields.each do |field|
        next unless field.is_a?(Hash)
        return if field_invalid?(field)
      end
    end

    # Required by FormService::Formula::Utils#formula_field_invalid?
    def handle_item_errors(error_info)
      add_error(error_info)
    end

    # Utils uses params[:action] and clone_operation? - provide params-like access
    def params
      @params_for_utils ||= { 'action' => @action }.with_indifferent_access
    end

    # Task form does not support clone - Utils formula_field_validator uses this
    def clone_operation?
      false
    end

    # Task fields admin API is always private – required by Utils#field_referenced_in_formula?
    def private_api?
      true
    end

    def field_invalid?(field)
      return validate_referenced_field_deletion(field) if field_being_deleted?(field)
      return false if (field['action'] || field[:action]) == 'delete'
      return true if validate_field_type(field)

      validate_field_by_type(field)
    end

    def validate_field_by_type(field)
      field_type = (field['type'] || field[:type]).to_i
      case field_type
      when Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text]
        validate_rte_field(field)
      when Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
        validate_attachment_field(field)
      else
        validate_formula_field(field) if formula_field?(field)
      end
    end

    def validate_referenced_field_deletion(field)
      return false unless field_referenced_in_formula?(field)

      field_name = field['label'] || field[:label]
      errors << I18n.t('itil.it_tasks.form_fields.field_referenced_in_formula', field_name: field_name)
      true
    end

    def validate_rte_field(_field)
      return false if rich_text_field_supported?

      add_error(:invalid_field_type)
      true
    end

    def validate_attachment_field(field)
      unless formula_or_attachment_field_supported?
        add_error(:invalid_field_type)
        return true
      end

      validate_attachment_limit(field)
      validate_allowed_file_types(field)
      false
    end

    def validate_formula_field(field)
      unless formula_or_attachment_field_supported?
        add_error(:formula_fields_not_supported)
        return true
      end

      formula_field_invalid?(field)
    end

    def validate_field_type(field)
      return false unless creating_field_with_invalid_type?(field)

      add_error(:invalid_field_type)
      true
    end

    def validate_attachment_limit(field)
      return unless invalid_max_attachment_limit?(field, Task::ApiTasksContants::ATTACHMENT_LIMIT_MIN, Task::ApiTasksContants::ATTACHMENT_LIMIT_MAX)

      errors << I18n.t('itil.it_tasks.form_fields.attachment.invalid_max_attachment_limit',
                        field_name: field['label'] || field[:label],
                        min_limit: Task::ApiTasksContants::ATTACHMENT_LIMIT_MIN,
                        max_limit: Task::ApiTasksContants::ATTACHMENT_LIMIT_MAX)
    end

    def validate_allowed_file_types(field)
      invalid_types = get_invalid_file_types(field)
      return if invalid_types.blank?

      errors << I18n.t('itil.it_tasks.form_fields.attachment.invalid_file_types',
                        field_label: field['label'] || field[:label])
    end

    def rte_field?(field)
      (field['type'] || field[:type]).to_i == Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text]
    end

    def attachment_field?(field)
      (field['type'] || field[:type]).to_i == Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
    end

    def valid_field_types
      Itil::ItTaskFormField::VALID_FIELD_TYPES
    end

    def formula_default_operands
      Itil::ItTaskFormField::DEFAULT_FORMULA_OPERANDS
    end

    def formula_referenced_field_names
      @formula_referenced_field_names ||= begin
        return Set.new unless task_form && formula_or_attachment_field_supported?

        compute_referenced_field_names_for_item(task_form)
      end
    end

    def formula_referenced_field_name(operand_name)
      operand_name
    end

    def formula_or_attachment_field_supported?
      Account.current.features_included?(:formula_attachment_fields) &&
        Account.current.itsm_task_new_field_types?
    end

    def rich_text_field_supported?
      Account.current.features_included?(:rte_fields) &&
        Account.current.itsm_task_new_field_types?
    end

    def add_error(error_info)
      message = error_message(error_info)
      errors << message unless errors.include?(message)
    end

    def error_message(error_info)
      if error_info.is_a?(Hash)
        error_type = error_info[:type]
        params_hash = error_info[:params] || {}
        I18n.t("custom_fields.#{error_type}", **params_hash)
      else
        I18n.t("custom_fields.#{error_info}")
      end
    end
  end
end
