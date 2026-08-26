# frozen_string_literal: true

module DocumentGenerator
  module Services
    class FormFieldValueValidator
      def self.validate_and_save(resolved_properties, requested_item, requested_doc)
        new(resolved_properties, requested_item, requested_doc).validate_and_save
      end

      def self.transform_and_validate(resolved_properties, form_fields, errors_object = nil)
        new(resolved_properties, nil, nil).transform_and_validate(form_fields)
      end

      def self.validate(resolved_properties, requested_item, requested_doc, form_fields)
        new(resolved_properties, requested_item, requested_doc).validate(form_fields)
      end

      attr_reader :errors
      def initialize(resolved_properties, requested_item = nil, requested_doc = nil)
        @resolved_properties = resolved_properties || {}
        @requested_item = requested_item
        @requested_doc = requested_doc
        @form_fields = []
        @transformed_properties = {}
        @errors = ActiveModel::Errors.new(self)
      end

      def validate_and_save
        return @resolved_properties unless should_validate?
        load_form_fields
        return @resolved_properties if @form_fields.blank?
        validate(@form_fields)
        transformed_props = preserve_table_and_html_placeholders(@transformed_properties)
        save_validated_properties(transformed_props)
        transformed_props
      end

      def validate(form_fields = nil)
        @form_fields = form_fields || @form_fields
        validate_mandatory_fields
        @transformed_properties = transform_and_validate
        self
      end

      def transform_and_validate(form_fields = nil)
        @form_fields = form_fields || @form_fields || []
        @transformed_properties = {}
        return @transformed_properties if @form_fields.blank?

        @form_fields.each do |field|
          process_field_transformation(field)
        end
        @transformed_properties
      end

      private

      def process_field_transformation(field)
        field_name = field.name
        field_type = DocumentTemplateForm::TYPE_TO_NAME[field.type]
        raw_value  = @resolved_properties[field_name]

        return @transformed_properties[field_name] = "" if raw_value.nil?

        value = extract_field_value(raw_value, field_type)
        return @transformed_properties[field_name] = value if table_or_html_placeholder?(value)

        @transformed_properties[field_name] = convert_and_validate(field, field_name, field_type, value)
      end

      def table_or_html_placeholder?(value)
        table_placeholder?(value) || html_placeholder?(value)
      end

      def convert_and_validate(field, field_name, field_type, value)
        transformed = convert_to_field_type(value, field_type, field, field_name)

        if conversion_or_validation_error?(transformed, value, field_type, field)
          add_validation_error(field_name, field_type, (transformed.nil? ? value : transformed))
          return ""
        end

        transformed
      rescue StandardError => e
        Rails.logger.error("FormFieldValueValidator: Failed to convert #{field_name}: #{e.message}")
        ""
      end

      def conversion_or_validation_error?(transformed, original_value, field_type, field)
        return true if transformed.nil? && original_value.present?
        return true if !valid_for_field_type?(transformed, field_type, field, original_value)

        false
      end

      private

      def parse_date_string(value)
        return nil if value.blank? || value.length <= 4

        parsed = Time.zone.parse(value) || DateTime.parse(value)
        parsed.try(:in_time_zone, Time.zone).try(:to_date)
      rescue TypeError, ArgumentError
        nil
      end

      def extract_field_value(raw_value, field_type)
        return raw_value unless raw_value.is_a?(Hash) && (raw_value.key?('value') || raw_value.key?('id'))

        case field_type&.to_sym
        when :lookup   then raw_value['id']
        when :dropdown then raw_value['id']
        else raw_value['value']
        end
      end

      def convert_to_field_type(value, field_type, field, field_name = nil)
        return value if field_type.nil? # Unknown field type, return value as-is

        case field_type.to_sym
        when :text, :paragraph
          convert_to_string(value)
        when :dropdown
          convert_to_dropdown(value, field, field_name)
        when :number
          convert_to_integer(value)
        when :decimal
          convert_to_decimal(value)
        when :date_time
          convert_to_date(value)
        when :checkbox
          convert_to_boolean(value)
        when :lookup
          convert_to_lookup(value, field, field_name)
        else
          value
        end
      rescue => e
        Rails.logger.error("FormFieldValueValidator: Failed to convert value for field #{field.name}: #{e.message}")
        nil
      end

      def convert_to_string(value)
        return nil if value.nil? || value.blank?
        # For paragraph/text fields, always convert to string even if value looks like a lookup ID
        # This prevents lookup validation from being triggered for non-lookup fields
        result = value.to_s
        result.presence
      end

      def convert_to_integer(value)
        return nil if value.blank?
        Integer(value.to_s)
      rescue ArgumentError, TypeError
        nil
      end

      def convert_to_decimal(value)
        return nil if value.blank?
        BigDecimal(value.to_s)
      rescue ArgumentError, TypeError
        nil
      end

      def convert_to_date(value)
        date = case value
               when String         then parse_date_string(value)
               when Time, DateTime then value.in_time_zone(Time.zone).to_date
               when Date           then value
        end
        # return nil if date.nil?

        format_date_for_document(date)
      rescue TypeError, ArgumentError
        nil
      end

      def convert_to_boolean(value)
        value == true
      end

      def convert_to_dropdown(value, field, field_name = nil)
        return nil if value.blank?
        choices = field.choices.to_a
        return nil if choices.blank?
        choice = find_dropdown_choice(value, choices)
        unless choice
          add_invalid_dropdown_error(field_name) if field_name
          return ""
        end
        choice.respond_to?(:value) ? choice.value : ""
      end

      def find_dropdown_choice(value, choices)
        return nil if value.nil? || choices.blank?
        choice_id = value.to_s.strip
        return nil if choice_id.blank?
        choices.find { |c| c.id == choice_id }
      end

      def convert_to_lookup(value, field, field_name = nil)
        return nil if value.blank?

        lookup_id = value
        lookup_id = lookup_id.to_i
        if lookup_id <= 0
          add_invalid_lookup_error(field_name) if field_name
          return nil
        end
        field_options = field.field_options || {}
        data_source = field_options['data_source']
        if data_source.blank?
          add_invalid_lookup_error(field_name) if field_name
          return nil
        end

        return nil unless valid_lookup_id_exists?(lookup_id, field, field_name)
        validate_and_replace_lookup_value(lookup_id, data_source, field_name, field)
      end

      def valid_lookup_id_exists?(lookup_id, field, field_name)
        handler = Object.new.extend(LookupFields::HandlerMethods)
        is_valid = handler.validate_lookup_field_value(field, lookup_id, nil, {})
        unless is_valid
          add_invalid_lookup_error(field_name) if field_name
          return false
        end
        true
      end

      def validate_and_replace_lookup_value(lookup_id, data_source, field_name, field = nil)
        display_attribute = field&.field_options&.dig('display_attribute')

        expected_value = if display_attribute.present? && display_attribute != 'name'
          get_display_value_by_attribute(lookup_id, data_source, display_attribute)
        else
          LookupFields::ViewHandler.get_datasource_value(data_source.to_i, lookup_id)
        end

        return nil if expected_value.blank?
        add_invalid_lookup_error(field_name) if field_name && expected_value.blank?
        expected_value
      end

      def get_display_value_by_attribute(lookup_id, data_source, display_attribute)
        datasource_class = (LookupFields::Constants::DATA_SOURCE_CLASSES[data_source.to_i] ||
                           LookupFields::Constants::ITAM_DATA_SOURCE_CLASSES[data_source.to_i])&.constantize
        return nil unless datasource_class

        datasource_token = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i] ||
                          LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i]
        scope = datasource_class.lookup_datasource_objects(lookup_id, datasource_token)
        record = scope.first
        return nil if user_deleted_or_forgotten?(record)
        record&.try(display_attribute.to_sym)
      end

      def user_deleted_or_forgotten?(record)
        return false if record.blank?
        (record.respond_to?(:deleted?) && record.deleted?) || (record.respond_to?(:forgotten?) && record.forgotten?)
      end

      def extract_provided_value(value)
        value.is_a?(Hash) ? (value['value'] || value[:value]) : nil
      end

      def valid_for_field_type?(value, field_type, field, _original_value = nil)
        return true if field_type.nil? || value.blank?

        case field_type.to_sym
        when :text, :paragraph, :dropdown, :date_time then value.is_a?(String)
        when :number   then value.is_a?(Integer)
        when :decimal  then value.is_a?(Numeric)
        when :checkbox then [true, false].include?(value)
        when :lookup   then value.present?
        else true
        end
      end

      def validate_mandatory_fields
        return if @form_fields.blank?

        @form_fields.each do |field|
          next unless field.required
          field_name = field.name
          property = @resolved_properties[field_name]
          add_mandatory_field_error(field_name) if property.blank? || (property.is_a?(Hash) && property.key?('value') && property['value'].blank?)
        end
      end

      def mandatory_value_missing?(value, field_type)
        case field_type&.to_sym
        when :checkbox
          false
        else
          value.blank?
        end
      end

      def add_validation_error(field_name, field_type, value)
        error_message = I18n.t(
          'js_translations.document_template.field_value_type_mismatch',
          field_name: field_name,
          field_type: field_type,
          value: value.inspect
        )
        @errors.add(:field_type_mismatch, error_message)
      end

      def add_mandatory_field_error(field_name)
        error_message = "#{field_name} Required field missing"
        @errors.add(:mandatory_field_missing, error_message)
      end

      def add_invalid_lookup_error(field_name)
        error_message = "#{field_name} Invalid lookup value"
        @errors.add(:invalid_lookup, error_message)
      end

      def add_invalid_dropdown_error(field_name)
        error_message = "#{field_name} Invalid dropdown choice"
        @errors.add(:invalid_dropdown, error_message)
      end

      def preserve_table_and_html_placeholders(transformed_props)
        form_field_names = @form_fields.map(&:name)
        @resolved_properties.each do |key, value|
          next if form_field_names.include?(key)
          transformed_props[key] = value if table_placeholder?(value) || html_placeholder?(value)
        end
        transformed_props
      end

      def table_placeholder?(value)
        return false unless value.is_a?(Hash)
        value['type'] == 'table' || value[:type] == 'table'
      end

      def html_placeholder?(value)
        return false unless value.is_a?(Hash)
        value['type'] == 'html_table' || value[:type] == 'html_table'
      end

      def should_validate?
        @resolved_properties.present? && @requested_item.present? && @requested_doc.present?
      end

      def load_form_fields
        document_template = @requested_item.item.document_template
        form = document_template&.form
        @form_fields = form&.fields || []
      end

      def save_validated_properties(transformed_props)
        return unless transformed_props.is_a?(Hash)
        @requested_doc.placeholder_meta = (@requested_doc.placeholder_meta || {}).merge(resolved_properties: transformed_props)
        save_to_flexifield(transformed_props)
      end

      def save_to_flexifield(validated_props)
        return if validated_props.blank?

        document_template = @requested_item.item.document_template
        form = document_template&.form
        return if form.blank?

        flexifield_props = validated_props.each_with_object({}) do |(field_name, value), result|
          field = form.fields.find { |f| f.name == field_name }
          field_type = field ? DocumentTemplateForm::TYPE_TO_NAME[field.type] : nil
          raw_value = @resolved_properties[field_name]
          result[field_name] = case field_type
                               when :lookup
                                 flexifield_id_value(raw_value, :integer)
                               when :dropdown
                                 flexifield_id_value(raw_value, :as_is)
                               when :date_time
                                 parse_date_for_db(value)
                               else
                                 value
          end
        end

        @requested_doc.assign_attributes(flexifield_props)
      end

      def flexifield_id_value(raw_value, id_type = :integer)
        id = (raw_value.is_a?(Hash) && raw_value.key?('id')) ? raw_value['id'] : raw_value
        return nil if id.blank?
        (id_type == :integer) ? id.to_i : id
      end

      def parse_date_for_db(formatted_date_str)
        return nil if formatted_date_str.blank?

        time_format = Account.current&.date_type(:short_account_date)
        Date.strptime(formatted_date_str, time_format).strftime('%Y-%m-%d')
      end

      def format_date_for_document(date)
        time_format = Account.current&.date_type(:short_account_date)
        date.strftime(time_format)
      end
    end
  end
end
