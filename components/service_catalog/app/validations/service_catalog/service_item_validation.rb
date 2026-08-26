# frozen_string_literal: true
module ServiceCatalog
  class ServiceItemValidation < ApiValidation
    include Catalog::ItemApiMethods
    include Catalog::CustomFieldHelper
    include FormService::Attachment::Utils

    attr_reader :params

    # Field types used for phase1
    CUSTOM_FIELD_TYPES = %w(custom_text custom_dropdown custom_checkbox custom_paragraph custom_date_time custom_decimal custom_big_number custom_url custom_static_rich_text custom_multi_select_dropdown).freeze

    def initialize(request_params, item = nil, allow_string_param = nil)
      super(request_params)
      @item = item
      @params = request_params
      set_formula_reference_field_names if formula_or_attachment_field_supported?
    end

    FIELD_VALIDATIONS = {
      label: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
      placeholder: { data_type: { rules: String } },
      required: { data_type: { rules: 'Boolean'} },
      field_options: { data_type: { rules: Hash, allow_nil: false } },
      visible_in_portal: { data_type: { rules: 'Boolean', allow_nil: false } },
      displayed_to_requester: { data_type: { rules: 'Boolean'} },
      requester_can_edit: { data_type: { rules: 'Boolean'} },
      choices: { data_type: { rules: Array, allow_nil: true } }, array: { data_type: { rules: Hash, allow_nil: false }},
      value: { data_type: { rules: String, allow_nil: false } },
      field_type: { data_type: { rules: String } }, custom_inclusion: { in: proc { |x| x.send(:allowed_custom_field_type) } }
    }

    ATTRS = [:name, :category_id, :description, :short_description, :cost, :cost_visibility, :delivery_time, :delivery_time_visibility, :visibility, :agent_group_visibility,
      :group_visibility, :custom_fields, :label, :placeholder, :required, :field_options, :visible_in_portal, :displayed_to_requester, :requester_can_edit, :choices, :value, :field_type, :id, :workspace_id]

    attr_accessor(*ATTRS, :agent_group_visibilities, :requester_group_visibilities, :agent_workspace_visibilities, :applicable_to_workspace_ids)

    validates :name, required: { allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
    validates :category_id, required: true, data_type: { rules: Integer, allow_nil: false }
    validates :description, :short_description, required: true, data_type: { rules: String }
    validates :cost, custom_numericality: { allow_blank: true, only_integer: false, greater_than: 0, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL, force_allow_string: true }
    validates :delivery_time, allow_blank: true, data_type: { rules: Integer}, numericality: { greater_than: 0 }
    validates :delivery_time_visibility, :cost_visibility, data_type: {rules: 'Boolean'}

    validates :visibility, required: true, custom_inclusion: { in: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN.values }
    validates :agent_group_visibility, custom_inclusion: { in: proc { WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope').values } }

    validates :agent_group_visibilities, data_type: { rules: Hash, allow_nil: false }
    validates_for_account :agent_workspace_visibilities, data_type: { rules: Hash, allow_nil: false }, mode: :itsm
    validates :group_visibility, custom_inclusion: { in: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY.values }
    validates :requester_group_visibilities, data_type: { rules: Hash, allow_nil: false }

    validates :custom_fields, data_type: { rules: Array, allow_nil: false }, array: { data_type: { rules: Hash, allow_nil: false }}

    validates :label, :placeholder, :required, :field_options, :visible_in_portal, :displayed_to_requester, :requester_can_edit, :choices, :value, :field_type, default_field:{
      field_validations: proc { |x| x.get_field_validations },
      required_fields: []
    }
    validates_for_account :applicable_to_workspace_ids, data_type: { rules: Array, allow_nil: true }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, mode: :msp
    validates_for_account :applicable_to_workspace_ids, data_type: { rules: Array, required: true, allow_nil: false, message: :blank }, mode: :msp, on: :create

    validate :custom_field_type, if: -> { custom_fields.present? }
    validate_for_account :validate_applicable_to_workspace_ids, mode: :msp, if: -> { applicable_to_workspace_ids.present? && errors[:applicable_to_workspace_ids].blank? }

    def get_field_validations
      FIELD_VALIDATIONS
    end

    # This validation for field type is added as interim fix as a proper validation for all the custom field attributes needs to be fixed/added - FS-235662
    def custom_field_type
      custom_fields.each_with_index do |cf|
        if custom_rich_text_field?(cf) && !rich_text_field_supported?
          next if skip_validation_for_downgraded_rte?(cf)
          if cf.dig('field_options', 'archived').to_s == 'false'
            errors.add(:custom_fields, I18n.t('catalog.category.item.rte_field_unarchive_blocked'))
            return
          end
        end
        errors.add(:custom_fields, I18n.t('catalog.category.item.api_invalid_field_type', field_name: cf[:label])) if invalid_custom_field_type?(cf)
        validate_prepopulation(cf)
        validate_reference_hash(cf)
        if custom_attachment_field?(cf)
          validate_attachment_field_options(cf)
          next
        end
        errors.add(:fields, I18n.t('catalog.category.item.field_referenced_in_formula', field_name: cf[:label]))  if formula_or_attachment_field_supported? &&
          validate_field_reference_in_formula?(cf)
        validate_formula_field_options(cf) if formula_field?(cf)
      end
    end

    def referenced_shared_field?(field)
      field&.dig(:reference).present?
    end

    def validate_reference_hash(field)
      reference_hash = field&.dig(:reference)
      validator = ServiceCatalog::ReferenceHashValidator.new(reference_hash, errors)
      return errors unless validator.valid?
    end

    def validate_prepopulation(field)
      validator = ::ReferenceForm::PrepopulationFieldTypeValidator.new(
        field&.dig(:field_options, :prepopulation_value),
        field[:field_type]
      )
      return if validator.valid?

      errors.add(:field_options, message: prepopulation_error_message(validator.error, field))
    end

    def validate_attachment_field_options(field)
      validate_attachments_limit(field)
      validate_allowed_file_types(field)
    end

    def validate_attachments_limit(attachment_field)
      attachment_limit = attachment_field.dig('field_options', 'max_attachment_limit')
      return if attachment_limit.is_a?(Integer) && !invalid_max_attachment_limit?(attachment_field,
                                                                                  Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN,
                                                                                  Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX)
      errors.add(:field_options, I18n.t('catalog.category.item.invalid_max_attachment_limit_service_item', field_name: attachment_field[:label]))
    end

    def validate_allowed_file_types(attachment_field)
      allowed = attachment_field.dig('field_options', 'allowed_file_types')
      invalid_file_types = get_invalid_file_types(attachment_field)
      return if invalid_file_types.blank? && valid_file_type_format?(allowed)
      errors.add(:field_options, I18n.t('catalog.category.item.invalid_allowed_file_types_service_item', field_name: attachment_field[:label])) unless valid_file_type_format?(allowed)
      errors.add(:field_options, I18n.t('catalog.category.item.invalid_allowed_file_types', invalid_types: "[#{invalid_file_types.join(', ')}]")) if invalid_file_types.present?
    end

    def validate_formula_field_options(field)
      field_id = field['id'] || field[:id]
      errors.add(:fields, I18n.t('catalog.category.item.formula_field_create_restricted', field_label: field[:label])) and return if field_id.blank?

      formula_validator = ::FormService::Formula::PublicApiFieldValidator.new(
        field,
        @params[:action],
        @formula_referenced_field_names,
        @item,
        formula_default_operands)
      return if formula_validator.valid?

      formula_validator_errors = formula_validator.error
      error_type, error_params = formula_validator_errors.is_a?(Hash) ? [formula_validator_errors[:type], formula_validator_errors[:params] || {}] : [formula_validator_errors, {}]
      errors.add(:fields, I18n.t("catalog.category.item.#{error_type}", **error_params))
    end

    def validate_applicable_to_workspace_ids
      errors.add(:applicable_to_workspace_ids, I18n.t('solutions.errors.invalid_workspace_ids')) if applicable_to_workspace_ids.size > 1 && applicable_to_workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    private

    def valid_file_type_format?(allowed)
      allowed.is_a?(Array) && allowed.all? { |file_type| file_type.is_a?(String) }
    end

    def invalid_custom_field_type?(field)
      field_type = field[:field_type] || field['field_type']
      return true if formula_field?(field) && !formula_or_attachment_field_supported?
      allowed_custom_field_type.exclude?(field_type) && !referenced_shared_field?(field)
    end

    def allowed_custom_field_type
      supported_field_types = CUSTOM_FIELD_TYPES.dup
      supported_field_types << FormService::Constants::CUSTOM_RICH_TEXT_FIELD_TYPE if rich_text_field_supported?
      supported_field_types << FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE if formula_or_attachment_field_supported?
      supported_field_types
    end

    def skip_validation_for_downgraded_rte?(field)
      # Return true to skip validation if feature is disabled and field is archived
      (field.dig('field_options', 'archived').to_s == 'true')
    end

    def prepopulation_error_message(error, field)
      error_message_map = {
        ::ReferenceForm::PrepopulationFieldTypeValidator::ERROR_TYPES[:unsupported_field] =>
          I18n.t('catalog.category.item.api_invalid_pre_population_field', field_name: field[:label]),
        ::ReferenceForm::PrepopulationFieldTypeValidator::ERROR_TYPES[:unsupported_value] =>
          I18n.t('catalog.category.item.invalid_pre_population_value', field_name: field[:label]),
        ::ReferenceForm::PrepopulationFieldTypeValidator::ERROR_TYPES[:multiple_values] =>
          I18n.t('catalog.category.item.multiple_placeholders_not_allowed', field_name: field[:label])
      }
      error_message_map[error] ||
        I18n.t('catalog.category.item.invalid_pre_population_value', field_name: field[:label])
    end

    def set_formula_reference_field_names
      # Pre-compute referenced field names once for this request
      @formula_referenced_field_names = @item.present? ? compute_referenced_field_names_for_item(@item) : Set.new
    end
  end
end
