# frozen_string_literal: true

require 'set'

# rubocop:disable Metrics/ClassLength, Cop/CopDisableFinder
module Catalog
  class DocumentTemplateFieldTypesValidation
    # :nocov:
    DEFAULT_FIELD_TYPE = DocumentTemplateForm::TYPE_TO_NAME[1]&.to_s
    PARAGRAPH_FIELD_TYPE = DocumentTemplateForm::TYPE_TO_NAME[6]&.to_s
    LOOKUP_FIELD_TYPE = DocumentTemplateForm::LOOKUP_FIELD_TYPE.to_s
    NUMBER_FIELD_TYPE = DocumentTemplateForm::TYPE_TO_NAME[8]&.to_s
    DECIMAL_FIELD_TYPE = DocumentTemplateForm::TYPE_TO_NAME[13]&.to_s
    DATE_TIME_FIELD_TYPE = DocumentTemplateForm::TYPE_TO_NAME[7]&.to_s
    DROPDOWN_FIELD_TYPE = DocumentTemplateForm::TYPE_TO_NAME[2]&.to_s
    CHECKBOX_FIELD_TYPE = DocumentTemplateForm::TYPE_TO_NAME[5]&.to_s
    # :nocov:
    def all_placeholders_with_field_type
      @all_placeholders_with_field_type ||= begin
        helper_object = Object.new.extend(Catalog::ItemsHelper).extend(ApplicationHelper)
        # Define current_account method on helper object to access Account.current
        helper_object.define_singleton_method(:current_account) { Account.current }
        doc_placeholders = helper_object.subject_place_holders(item)
        doc_placeholders[:service_item].concat(ApplicationHelper.sr_field_placeholders)
        all_placeholders = helper_object.document_generator_fields.merge!(doc_placeholders)
        extract_placeholders_hash(all_placeholders)
      end
    end

    def extract_placeholders_hash(placeholders_data)
      placeholders_hash = Hash.new { |h, k| h[k] = [] }
      extract_from_value(placeholders_data, placeholders_hash)
      placeholders_hash.transform_values(&:freeze).freeze
    end

    # Recursively extracts placeholders with field_type from nested Array and Hash structures.
    #
    # Output Format:
    #   {
    #     'text' => ['{{ticket.id}}', '{{ticket.status}}'],
    #     'date_time' => ['{{ticket.created_at}}', '{{ticket.created_at_iso}}'],
    #     'number' => ['{{ticket.priority}}']
    #   }
    #   Keys are field_type strings, values are arrays of placeholder strings grouped by type.
    #
    # Array Example:
    #   ['{{ticket.id}}', 'Label', 'Description', 'key', { field_type: 'text' }]
    #   => Extracts: placeholders_hash['text'] << '{{ticket.id}}'
    #
    # Array with nested Example:
    #   ['{{ticket.created_at}}', 'Label', 'Description', 'key', {
    #     field_type: 'date_time',
    #     nested: [['{{ticket.created_at_iso}}', 'ISO', '', 'key', { field_type: 'date_time' }]]
    #   }]
    #   => Extracts: placeholders_hash['date_time'] << '{{ticket.created_at}}' << '{{ticket.created_at_iso}}'
    #
    # Hash Example:
    #   {
    #     tickets: [['{{ticket.id}}', 'Label', 'Description', 'key', { field_type: 'text' }]],
    #     ticket_fields: [['{{ticket.status}}', 'Label', 'Description', 'key', { field_type: 'text' }]]
    #   }
    #   => Extracts: placeholders_hash['text'] << '{{ticket.id}}' << '{{ticket.status}}'
    #
    # @param value [Array, Hash] The data structure to extract placeholders from
    # @param placeholders_hash [Hash] Accumulator hash mapping field_type => [placeholders]
    def extract_from_value(value, placeholders_hash)
      case value
      when Array
        extract_placeholder_from_array(value, placeholders_hash)
        value.each { |item| extract_from_value(item, placeholders_hash) }
      when Hash
        value.each_value { |val| extract_from_value(val, placeholders_hash) }
      end
    end

    def extract_placeholder_from_array(value, placeholders_hash)
      # Check for the specific 5-element format used in subject_place_holders
      return unless value.length >= 5 && value[4].is_a?(Hash)

      config = value[4].with_indifferent_access
      placeholder_text = value[0]
      field_type = config[:field_type]

      placeholders_hash[field_type.to_s] << placeholder_text if placeholder_text.is_a?(String) && field_type.present?

      # Handle recursive nested definitions within the config
      nested = config[:nested]
      extract_from_value(nested, placeholders_hash) if nested.is_a?(Array)
    end

    attr_reader :item, :errors, :doc_template_param

    def initialize(item, doc_template_param: nil)
      @item = item
      @doc_template_param = doc_template_param
      @errors = []
    end

    def validate
      return true unless should_validate?
      mappings = parse_doc_template_param
      return true if mappings.blank?
      form_fields = build_form_fields_index
      validate_all_field_types(mappings, form_fields)
      errors.empty?
    end

    private

    def should_validate?
      return false unless Account.current.esm_doc_list_view?
      return false if item.document_template.blank?
      return false if item.document_template.form.blank?
      true
    end

    def parse_doc_template_param
      if doc_template_param.is_a?(String)
        JSON.parse(doc_template_param)
      else
        doc_template_param
      end
    rescue JSON::ParserError
      {}
    end

    def build_form_fields_index
      item.document_template.form.fields.index_by(&:name)
    end

    def validate_all_field_types(mappings, form_fields)
      placeholder_hash = all_placeholders_with_field_type

      mappings.each do |field_name, field_config|
        form_field = form_fields[field_name]
        next unless should_validate_field?(field_config, form_field)

        validate_by_field_type(field_name, field_config, form_field, placeholder_hash)
      end
    end

    private

    def should_validate_field?(field_config, form_field)
      field_type = field_config['type']
      placeholder_value = field_config['value']

      return false if field_type == DEFAULT_FIELD_TYPE || field_type == PARAGRAPH_FIELD_TYPE
      return false unless field_type.present? && placeholder_value.present?
      return false if form_field.blank?

      true
    end

    def validate_by_field_type(field_name, field_config, form_field, placeholder_hash)
      field_type = field_config['type']

      case field_type
      when LOOKUP_FIELD_TYPE   then validate_lookup(field_name, field_config, form_field)
      when DROPDOWN_FIELD_TYPE then validate_dropdown_choice(field_name, field_config, form_field)
      when CHECKBOX_FIELD_TYPE then validate_boolean_field_value(field_name, field_config)
      when NUMBER_FIELD_TYPE   then validate_number_field_value(field_name, field_config)
      when DECIMAL_FIELD_TYPE  then validate_decimal_field_value(field_name, field_config)
      when DATE_TIME_FIELD_TYPE then validate_date_time_field_value(field_name, field_config)
      else
        validate_field_type_with_placeholder(field_name, field_config['value'], field_type, placeholder_hash)
      end
    end

    def validate_lookup(field_name, field_config, form_field)
      validate_lookup_data_source(field_name, field_config, form_field)
      validate_lookup_value_exists(field_name, field_config, form_field)
    end

    def validate_field_type_with_placeholder(field_name, placeholder_value, expected_field_type, placeholder_hash)
      if placeholder_value.to_s.start_with?('{{')
        actual_field_types = placeholder_hash.select { |_type, placeholders| placeholders.include?(placeholder_value) }.keys
        if actual_field_types.empty?
          add_placeholder_not_found_error(field_name, placeholder_value)
          return
        end

        actual_field_types = actual_field_types.sort_by { |type| (type == DEFAULT_FIELD_TYPE) ? 1 : 0 }

        return if actual_field_types.include?(expected_field_type)
        add_field_type_error(field_name, actual_field_types.first, expected_field_type)
      else
        return if expected_field_type == DEFAULT_FIELD_TYPE
        add_field_type_error(field_name, DEFAULT_FIELD_TYPE, expected_field_type)
      end
    end

    def validate_lookup_data_source(field_name, field_config, form_field)
      actual_data_source = field_config['data_source']
      field_opts = form_field.field_options
      expected_data_source = field_opts.present? ? field_opts.dig('data_source') : nil

      return if actual_data_source.blank? || expected_data_source.blank?
      return if actual_data_source.to_i == expected_data_source.to_i

      add_data_source_error(field_name, expected_data_source, actual_data_source)
    end

    def validate_lookup_value_exists(field_name, field_config, form_field)
      lookup_id = field_config['id']
      return if lookup_id.blank?
      lookup_id = lookup_id.to_i
      return if lookup_id <= 0
      handler = Object.new.extend(LookupFields::HandlerMethods)
      is_valid = handler.validate_lookup_field_value(form_field, lookup_id, nil, {})
      unless is_valid
        add_lookup_value_error(field_name, lookup_id)
        return
      end
      return unless user_lookup_with_deleted_or_forgotten_user?(form_field, lookup_id)
      add_lookup_value_error(field_name, lookup_id)
    end

    def user_lookup_with_deleted_or_forgotten_user?(form_field, lookup_id)
      field_opts = form_field.field_options
      data_source = field_opts.present? ? field_opts.dig('data_source').to_i : 0
      klass_name = LookupFields::Constants::DATA_SOURCE_CLASSES[data_source] ||
                   LookupFields::Constants::ITAM_DATA_SOURCE_CLASSES[data_source]
      return false if klass_name.blank?
      datasource_class = klass_name.constantize
      return false unless datasource_class == User
      user = User.where(account_id: Account.current.id).find_by(id: lookup_id)
      return false if user.blank?
      user.deleted? || user.forgotten?
    end

    def validate_dropdown_choice(field_name, field_config, form_field)
      actual_field_value = field_config['id']
      choices = form_field.choices
      return if choices.blank?
      expected_values = choices.compact.map(&:id)
      return if expected_values.include?(actual_field_value)

      add_data_source_error(
        field_name,
        expected_values.join(', '),
        actual_field_value
      )
    end

    def validate_boolean_field_value(field_name, field_config)
      actual_field_value = field_config['value']
      return if [true, false, 'true', 'false', 1, 0, '1', '0'].include?(actual_field_value)

      add_field_type_error(field_name, actual_field_value.inspect, 'boolean')
    end

    def validate_number_field_value(field_name, field_config)
      actual_field_value = field_config['value']
      return if actual_field_value.blank?

      return if actual_field_value.to_s.start_with?('{{')
      begin
        Integer(actual_field_value.to_s)
      rescue ArgumentError, TypeError
        add_field_type_error(field_name, actual_field_value.inspect, 'number')
      end
    end

    def validate_decimal_field_value(field_name, field_config)
      actual_field_value = field_config['value']
      return if actual_field_value.blank?

      # If it's a placeholder, skip validation (will be validated by validate_field_type_with_placeholder)
      return if actual_field_value.to_s.start_with?('{{')

      # Validate if it's a valid numeric value
      begin
        BigDecimal(actual_field_value.to_s)
      rescue ArgumentError, TypeError
        add_field_type_error(field_name, actual_field_value.inspect, 'decimal')
      end
    end

    def validate_date_time_field_value(field_name, field_config)
      actual_field_value = field_config['value']
      return if actual_field_value.blank?
      return if actual_field_value.to_s.start_with?('{{')
      begin
        Time.zone.parse(actual_field_value.to_s) || DateTime.parse(actual_field_value.to_s)
      rescue ArgumentError, TypeError
        add_field_type_error(field_name, actual_field_value.inspect, 'date_time')
      end
    end

    def add_field_type_error(field_name, actual_type, expected_type)
      error_message = I18n.t(
        'js_translations.document_template.field_type_mismatch',
        field_name: field_name,
        actual_type: actual_type,
        expected_type: expected_type
      )
      errors << error_message
      item.errors.add(:doc_template, error_message)
    end

    def add_data_source_error(field_name, expected_source, actual_source)
      error_message = I18n.t(
        'js_translations.document_template.data_source_mismatch',
        field_name: field_name,
        expected_source: expected_source,
        actual_source: actual_source
      )
      errors << error_message
      item.errors.add(:doc_template, error_message)
    end

    def add_placeholder_not_found_error(field_name, placeholder)
      error_message = I18n.t(
        'js_translations.document_template.placeholder_not_found',
        field_name: field_name,
        placeholder: placeholder
      )
      errors << error_message
      item.errors.add(:doc_template, error_message)
    end

    def add_lookup_value_error(field_name, lookup_id)
      error_message = I18n.t(
        'js_translations.document_template.invalid_lookup_value',
        field_name: field_name,
        lookup_id: lookup_id
      )
      errors << error_message
      item.errors.add(:doc_template, error_message)
    rescue I18n::MissingTranslationData
      error_message = "#{field_name} Invalid lookup value: #{lookup_id}"
      errors << error_message
      item.errors.add(:doc_template, error_message)
    end

    def add_lookup_value_mismatch_error(field_name, provided_value, expected_value)
      error_message = I18n.t(
        'js_translations.document_template.lookup_value_mismatch',
        field_name: field_name,
        provided_value: provided_value,
        expected_value: expected_value
      )
      errors << error_message
      item.errors.add(:doc_template, error_message)
    rescue I18n::MissingTranslationData
      error_message = "#{field_name} Lookup value mismatch: provided '#{provided_value}', expected '#{expected_value}'"
      errors << error_message
      item.errors.add(:doc_template, error_message)
    end
  end
end
# rubocop:enable Metrics/ClassLength, Cop/CopDisableFinder
