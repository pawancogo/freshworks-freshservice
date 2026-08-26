# frozen_string_literal: true
module ReferenceForm
  class FieldValidation < ApiValidation
    include FormService::Attachment::Utils

    attr_reader :label, :placeholder, :required, :position, :fields, :choices, :field_options, :field_type, :visible_in_portal, :displayed_to_requester, :requester_can_edit, :visible_in_agent_portal,
                :visible_in_public, :required_for_create, :required_for_closure, :data_source, :conditions, :same_as_agent, :content_name, :pdf, :dependent, :date_only, :link, :all_forms, :form_ids, :field, :action,
                :max_attachment_limit, :allowed_file_types

    GENERIC_CUSTOM_FIELD_TYPES = %w(custom_text custom_dropdown custom_checkbox custom_paragraph custom_date_time custom_decimal custom_big_number custom_url custom_static_rich_text custom_multi_select_dropdown nested_field).freeze
    PRIVATE_CUSTOM_FIELD_TYPES = (GENERIC_CUSTOM_FIELD_TYPES | %w(custom_lookup_bigint custom_multi_lookup)).freeze
    PUBLIC_CUSTOM_FIELD_TYPES = GENERIC_CUSTOM_FIELD_TYPES
    PARENT_LEVEL = 1
    CHILD_LEVEL = 2
    VALID_CHOICE_FIELD_TYPES = %w(custom_dropdown custom_multi_select_dropdown nested_field).freeze
    NON_PLACE_HOLDER_FIELD_TYPES = %w(custom_dropdown custom_multi_select_dropdown custom_checkbox custom_date_time custom_static_rich_text custom_attachment)
    MIN_LENGTH = 1
    CONTENT_MAX_LENGTH = 2000

    validates :label, required: true, if: -> { action == :create && field_type != 'custom_static_rich_text' }
    validates :label, data_type: { rules: String }
    validates :placeholder, data_type: { rules: String }
    validates :required, data_type: { rules: 'Boolean' }
    validates :position, allow_blank: true,  data_type: { rules: Integer, allow_nil: false }, numericality: { only_integer: true, minimum: 1 }
    validates :fields, data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: Hash, allow_nil: false }}
    validates :choices, data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: Hash, allow_nil: false }}
    validates :field_type, required: true, data_type: { rules: String }, custom_inclusion: { in: proc { |x| x.public_api_request? ? x.send(:supported_public_custom_field_types) : x.send(:supported_private_custom_field_types) }, allow_nil: false }, if: -> { action == :create }
    validates :allowed_file_types, data_type: { rules: Array }, array: { data_type: { rules: String } }, allow_nil: false
    validates :max_attachment_limit, required: true, if: -> { action == :create && field_type == 'custom_attachment' }
    validates :max_attachment_limit, data_type: { rules: Integer }, allow_nil: true, numericality: { greater_than_or_equal_to: Catalog::ItemConstants::ATTACHMENT_LIMIT_MIN,
                                                                                    less_than_or_equal_to: Catalog::ItemConstants::ATTACHMENT_LIMIT_MAX,
                                                                                    message: I18n.t('catalog.category.item.invalid_max_attachment_limit') }
    validates_absence_of :field_type, if: -> { action == :update }

    validates :field_options, data_type: { rules: Hash, allow_nil: false }
    validates :visible_in_portal, data_type: { rules: 'Boolean', allow_nil: false }
    validates :displayed_to_requester, data_type: { rules: 'Boolean'}
    validates :requester_can_edit, data_type: { rules: 'Boolean'}
    validates :visible_in_agent_portal, data_type: { rules: 'Boolean'}
    validates :visible_in_public, data_type: { rules: 'Boolean'}
    validates :required_for_create, data_type: { rules: 'Boolean'}
    validates :required_for_closure, data_type: { rules: 'Boolean'}
    validates :dependent, data_type: { rules: 'Boolean'}
    validates :date_only, data_type: { rules: 'Boolean'}
    validates :conditions, data_type: { rules: Hash, allow_nil: true }
    validates :same_as_agent, data_type: { rules: 'Boolean'}
    validates :content_name, data_type: { rules: String }, custom_length: { minimum: 1, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
    validates :pdf, data_type: { rules: 'Boolean'}

    validates :link, data_type: { rules: Hash }
    validates :all_forms, data_type: { rules: 'Boolean' }
    validates :form_ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 }}

    validate :validate_empty_choices
    validate :validate_content_name_presence
    validate :validate_choices, if: -> { choices.present? }
    validate :validate_fields, if: -> { fields.present? }
    validate :validate_field_options, if: -> { field_options.present? }
    validate :validate_custom_validation, if: -> { field_options.present? }
    validate :validate_content_text, if: -> { errors[:label].blank? }
    validate :validate_label_length, if: -> { label.present? && errors[:label].blank? }
    validate :validate_label_uniqueness, if: -> { action == :update && field.present? }
    validate :validate_link, if: -> { link.present? }
    validate :validate_placeholder_support, if: -> { placeholder.present? }
    validate :validate_data_source, if: -> { data_source.present? }
    validate :validate_shared_attachment_allowed_file_types_whitelist, if: -> { Account.current.whitelisted_attachment_extensions? && shared_attachment_field_type? }

    def initialize(params, options = {}, field = nil)
      @action = options[:action]
      @field = field
      super(params)
    end

    def public_api_request?
      !Current.private_api?
    end

    private

    # Create sends `field_type`; update forbids it (validates_absence_of). Whitelist checks must still run for
    # attachment fields on update using the persisted field's type.
    def shared_attachment_field_type?
      effective_attachment_field_type.to_s == FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE
    end

    def effective_attachment_field_type
      field_type.presence || field&.service_field_type
    end

    def validate_placeholder_support
      errors.add(:placeholder, message: I18n.t('reference_form.validation.invalid_placeholder')) and return if NON_PLACE_HOLDER_FIELD_TYPES.include?(field_type || field&.service_field_type.to_s)
    end

    def validate_empty_choices
      errors.add(:choices, message: I18n.t('reference_form.validation.empty_choices')) and return if VALID_CHOICE_FIELD_TYPES.include?(field_type || field&.field_type.to_s) && choices.blank?
    end

    def validate_choices
      errors.add(:choices, message: I18n.t('reference_form.validation.invalid_choices')) and return unless VALID_CHOICE_FIELD_TYPES.include?(field_type || field&.field_type.to_s)
      validate_choices_with_level(choices, PARENT_LEVEL)
    end

    def validate_choices_with_level(level_choices, level)
      indx = 0
      while indx < level_choices.size
        choice_validator = ReferenceForm::ChoiceValidation.new(level_choices[indx])
        indx += 1 and next if choice_validator.valid?
        choice_validator.errors.each do |choice_error|
          errors.add("choice_level_#{level}_#{indx + 1}_#{choice_error.attribute}", choice_error.type, **choice_error.options)
        end
        indx += 1
      end
    end

    def validate_fields
      errors.add(:fields, message: I18n.t('reference_form.validation.invalid_nested_field')) and return unless field_type == 'nested_field' || field&.field_type.to_s == 'nested_field'
      fields.each do |field|
        validate_fields_with_level(field, CHILD_LEVEL)
      end
    end

    def supported_private_custom_field_types
      supported_field_types = PRIVATE_CUSTOM_FIELD_TYPES.dup
      if sr_new_fields_enabled?
        supported_field_types << 'custom_rich_text' if rte_field_supported?
        supported_field_types << 'custom_attachment' if attachment_field_supported?
      end
      supported_field_types
    end

    def supported_public_custom_field_types
      supported_field_types = PUBLIC_CUSTOM_FIELD_TYPES.dup
      if sr_new_fields_enabled?
        supported_field_types << 'custom_rich_text' if rte_field_supported?
        supported_field_types << 'custom_attachment' if attachment_field_supported?
      end
      supported_field_types
    end

    def sr_new_fields_enabled?
      Account.current.itsm_sr_new_fields? && Account.current.support_v2?
    end

    def attachment_field_supported?
      Account.current.features_included?(:formula_attachment_fields)
    end

    def rte_field_supported?
      Account.current.features_included?(:rte_fields)
    end

    def validate_fields_with_level(level_field, level)
      validate_single_field(level_field, level)
      validate_choices_with_level(level_field[:choices], level)
      level_field[:fields].each do |field|
        validate_fields_with_level(field, level + 1)
      end
    end

    def validate_single_field(field, level)
      nf_validator = ReferenceForm::NestedFieldValidation.new(field)
      return unless nf_validator.valid?
      nf_validator.errors.each do |nf_error|
        errors.add("field_level_#{level}_#{nf_error.attribute}", nf_error.type, **nf_error.options)
      end
    end

    def validate_custom_validation
      type = ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[field_type&.to_sym] || field&.type
      field_hash = {
        type: type,
        label: label,
        field_options: field_options
      }
      validator = Catalog::CustomValidationFieldValidator.new(field_hash)
      return if validator.valid?

      errors.add(:field_options, message: I18n.t("catalog.category.item.#{validator.error[:type]}", **validator.error[:params]))
    end

    def validate_field_options
      errors.add(:displayed_to_requester, message: :boolean_true) if (field_options[:displayed_to_requester] == false) && (field_options[:requester_can_edit] == true)
      # public API nested field creation is not allowed in phase 1
      errors.add(:field_options, message: I18n.t('reference_form.validation.invalid_nested_field')) and return if public_api_request? && field_options&.dig(:dependent) == true
      validate_prepopulation
    end

    def validate_prepopulation
      prepop_value = field_options.dig('prepopulation_value')
      type = field_type || field&.type # field_type in case of create and field&.type in case of update action
      validator = ReferenceForm::PrepopulationFieldTypeValidator.new(prepop_value, type)
      return if validator.valid?

      errors.add(:prepopulation_value, message: I18n.t('reference_form.validation.invalid_pre_population_field')) if validator.error == PrepopulationFieldTypeValidator::ERROR_TYPES[:unsupported_field]

      errors.add(:prepopulation_value, message: I18n.t('reference_form.validation.invalid_pre_population_value')) if validator.error == PrepopulationFieldTypeValidator::ERROR_TYPES[:unsupported_value]

      errors.add(:prepopulation_value, message: I18n.t('reference_form.validation.multiple_placeholders_not_allowed')) if validator.error == PrepopulationFieldTypeValidator::ERROR_TYPES[:multiple_values]
    end

    def validate_content_text
      errors.add(:label_content, message: :content_is_required, code: :content_required) if label == '' && (field_type || field&.field_type) == 'custom_static_rich_text'
    end

    def validate_label_length
      effective_length, max_length =
        if content_field_label?
          # Mirror Formserv::ContentFieldMethods#trim_content_details so the API rejection
          # contract matches the model-layer check used for Service Item content fields.
          # Froala wraps content in <div>/<span>/inline styles that bloat the raw string
          # well past 2000 chars even when the visible text is short (FS-358996).
          [Nokogiri::HTML(CGI.unescapeHTML(label.to_s)).text.length, CONTENT_MAX_LENGTH]
        else
          [label.length, ApiConstants::MAX_LENGTH_STRING]
        end
      return unless effective_length > max_length

      errors.add(:label, :too_long, current_count: effective_length, element_type: 'characters', max_count: max_length, code: :too_long)
    end

    def content_field_label?
      field_type == 'custom_static_rich_text' || field&.content_field?
    end

    def validate_label_uniqueness
      current_label = field.content_field? ? field_options&.dig(:content_name) : label
      return if current_label.blank?
      current_label = current_label.parameterize('_')
      field._parent_form.flat_fields.each do |flat_field|
        next if field.id == flat_field.id
        if current_label == flat_field.label_value.parameterize('_')
          errors.add(:label, message: :duplicate_field_label, code: :duplicate_label)
          break
        end
      end
    end

    def validate_content_name_presence
      errors.add(:label, message: I18n.t('reference_form.validation.empty_content_name')) if (field_type == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text].to_s || field&.content_field?) && field_options.present? && field_options[:content_name].blank?
    end

    def validate_link
      errors.add(:link, message: I18n.t('reference_form.validation.invalid_link_attributes')) if (all_forms == true) && form_ids.present?
    end

    def validate_data_source
      return if valid_data_source?

      errors.add(:data_source, message: I18n.t('reference_form.validation.invalid_data_source'))
    end

    private

    def valid_data_source?
      data_source_numeric_valid? || bo_lookup_valid? || numeric_string_valid?
    end

    # Parity with ServiceCatalog::ServiceItemValidation#validate_allowed_file_types (global attachment whitelist).
    # `allowed_file_types` comes from params; ApiValidation#set_instance_variables recurses into `field_options`
    # and sets this attribute when the client nests allowed_file_types there.
    def validate_shared_attachment_allowed_file_types_whitelist
      allowed = allowed_file_types || []
      envelope = {
        'field_type' => FormService::Constants::CUSTOM_ATTACHMENT_FIELD_TYPE,
        'field_options' => { 'allowed_file_types' => allowed }
      }.with_indifferent_access

      invalid = get_invalid_file_types(envelope)
      return if invalid.blank?

      errors.add(
        :field_options,
        I18n.t('catalog.category.item.invalid_allowed_file_types', invalid_types: "[#{invalid.join(', ')}]")
      )
    end

    def data_source_numeric_valid?
      data_source.is_a?(Numeric) &&
        (::LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY.key?(data_source) || ::LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY.key?(data_source))
    end

    def bo_lookup_valid?
      data_source.is_a?(String) && data_source.start_with?('bo_')
    end

    def numeric_string_valid?
      data_source.is_a?(String) &&
        data_source.match?(/^\d+$/) &&
        (::LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY.key?(data_source.to_i) || ::LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY.key?(data_source.to_i))
    end
  end
end
