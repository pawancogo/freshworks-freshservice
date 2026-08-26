# frozen_string_literal: true

module DocumentGenerator
  module Services
    class PropertyResolver
      include DateTimeFormatter

      VISIBLE_SR_ITEM_FIELDS = 'ticket.visible_service_item_fields'
      SR_ITEM_FIELDS = 'ticket.service_item_fields'

      def initialize(service_request, render_hash, props, requested_item: nil, template_key: nil)
        @service_request = service_request
        @render_hash = render_hash
        @props = (props || {}).dup
        @requested_item = requested_item
        @template_key = template_key
      end

      LOOKUP_DROPDOWN_TYPES = %w[lookup dropdown].freeze

      def resolve_mapping
        @props ||= {}
        @props.each do |key, placeholder|
          next if placeholder.blank?

          placeholder_value, _ = extract_placeholder_value(placeholder)
          field_type = get_field_type(key, placeholder_value)
          value_slice = value_slice_for(key, placeholder_value, field_type, placeholder)
          next if value_slice.nil?

          keys = %w[value]
          keys << 'id' if LOOKUP_DROPDOWN_TYPES.include?(field_type.to_s)
          keys << 'data_source' if field_type.to_s == 'lookup'
          @props[key] = value_slice.slice(*keys).transform_values { |v| v.nil? ? '' : v }.merge('type' => field_type.to_s)
        end
        @props
      end

      # Returns value_slice hash to write, or nil if already assigned (caller should next).
      # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity, Cop/CopDisableFinder
      def value_slice_for(key, placeholder_value, field_type, placeholder)
        unless @template_key == 'field_name'
          if skip_placeholder?(key, placeholder_value, field_type)
            @props[key] = ''
          else
            resolved = resolve_placeholder_type(placeholder_value)
            @props[key] = table_or_html?(resolved) ? resolved : resolved.to_s
          end
          return nil
        end

        return { 'value' => '', 'id' => '' } if skip_placeholder?(key, placeholder_value, field_type)

        resolved = resolve_placeholder_type(placeholder_value)
        if table_or_html?(resolved)
          @props[key] = wrap_table_or_html_value(resolved)
          return nil
        end

        resolved = resolve_by_field_type(field_type, placeholder_value, key, placeholder)
        return resolved if resolved.is_a?(Hash) && !table_or_html?(resolved)
        unless resolved.is_a?(Hash)
          value_to_return = (field_type == 'checkbox') ? resolved : to_scalar_string(resolved)
          return { 'value' => value_to_return }
        end

        @props[key] = resolved
        nil
      end

      def table_or_html?(value)
        table_placeholder?(value) || html_placeholder?(value)
      end

      def wrap_table_or_html_value(resolved)
        type_str = (resolved['type'] || resolved[:type]).to_s
        { 'type' => type_str, 'value' => resolved }
      end

      def get_expected_display_value(lookup_id, data_source, form_field)
        display_attribute = form_field&.field_options&.dig('display_attribute')

        if display_attribute.present? && display_attribute != 'name'
          get_display_value_by_attribute(lookup_id, data_source, display_attribute)
        else
          value = get_display_value_by_attribute(lookup_id, data_source, 'name')
          return value if value.present?
          datasource_class = (LookupFields::Constants::DATA_SOURCE_CLASSES[data_source] ||
                              LookupFields::Constants::ITAM_DATA_SOURCE_CLASSES[data_source])&.constantize
          return nil if datasource_class == User
          LookupFields::ViewHandler.get_datasource_value(data_source, lookup_id)
        end
      end

      def get_display_value_by_attribute(lookup_id, data_source, display_attribute)
        datasource_class = (LookupFields::Constants::DATA_SOURCE_CLASSES[data_source] ||
                           LookupFields::Constants::ITAM_DATA_SOURCE_CLASSES[data_source])&.constantize
        return nil unless datasource_class

        datasource_token = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source] ||
                           LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[data_source]
        scope = datasource_class.lookup_datasource_objects(lookup_id, datasource_token)
        record = scope.first
        return nil if user_deleted_or_forgotten?(record)
        record&.try(display_attribute.to_sym)
      end

      def user_deleted_or_forgotten?(record)
        return false if record.blank?
        (record.respond_to?(:deleted?) && record.deleted?) || (record.respond_to?(:forgotten?) && record.forgotten?)
      end

      private

      def skip_placeholder?(key, placeholder_value, field_type)
        placeholder_value.nil? || (placeholder_value.is_a?(String) && placeholder_value.strip.empty?)
      end

      def lookup_or_dropdown_placeholder?(placeholder)
        placeholder.is_a?(Hash) && (
          placeholder['type'].in?(%w[lookup dropdown]) ||
          placeholder.key?('id')
        )
      end

      def extract_placeholder_value(placeholder)
        if placeholder.is_a?(Hash) && placeholder.key?('value')
          value = placeholder['value']
          value = value['value'] if value.is_a?(Hash) && value.key?('value')
          [value, true]
        elsif placeholder.is_a?(String)
          [placeholder, false]
        else
          [nil, false]
        end
      end

      def get_field_type(key, placeholder_value)
        form_field = @requested_item&.item&.document_template&.form&.fields&.find { |f| f.name == key }
        return DocumentTemplateForm::TYPE_TO_NAME[form_field.type]&.to_s if form_field&.type_as_token.present?

        return 'date_time' if date_field_fallback?(placeholder_value, key)
        nil
      end

      def extract_placeholder_path(placeholder_value)
        return nil unless placeholder_value.is_a?(String)
        matches = placeholder_value.scan(/{{\s*(.*?)\s*}}/).flatten
        matches.first
      end

      def date_field_fallback?(placeholder_value, key)
        return false unless placeholder_value.present? && @service_request.present?

        sr_date_fields = @service_request.flexifield.flexifield_def.date_ff_aliases
        data_split = placeholder_value.to_s.split('.').last.try(:chomp, '}}')
        return if data_split.blank?
        field_name = "#{data_split}_#{Account.current.id}"

        sr_date_fields.include?(field_name) && @props[key].present? || data_split == 'due_by_time'
      end

      # Main resolution methods. Each returns "" or a Hash (with 'value', and 'id' for lookup/dropdown) for resolve_mapping to merge or assign.
      def resolve_by_field_type(field_type, placeholder_value, key, placeholder_map)
        # Stored data was lookup/dropdown but current type is not → clear value and id
        if lookup_or_dropdown_placeholder?(placeholder_map) && !%w[lookup dropdown].include?(field_type.to_s)
          return { 'value' => false } if field_type.to_s == 'checkbox'
          return { 'value' => '', 'id' => '' }
        end

        case field_type
        when 'checkbox'
          resolve_boolean(resolve_placeholder_type(placeholder_value))
        when 'lookup'
          resolve_lookup_field(placeholder_value, key)
        when 'dropdown'
          resolve_dropdown_field(placeholder_value, key)
        when 'date_time'
          resolve_date_time_field(placeholder_value, key)
        when 'numeric'
          resolve_to_integer(resolve_placeholder_type(placeholder_value))
        when 'decimal'
          resolve_to_decimal(resolve_placeholder_type(placeholder_value))
        else
          scalar_resolved_value(placeholder_value)
        end
      end

      def resolve_lookup_display_value(placeholder_map)
        lookup_id = placeholder_map['id'].to_i
        data_source = placeholder_map['data_source']
        return nil if data_source.blank?

        get_expected_display_value(lookup_id, data_source.to_i, nil)
      rescue StandardError
        nil
      end

      def resolve_placeholder_type(placeholder)
        return placeholder unless placeholder.is_a?(String)

        placeholder_path = extract_placeholder_path(placeholder)

        if placeholder.include?('wordtable') && placeholder.include?('endwordtable')
          { type: 'table', display_label: I18n.t('admin.placeholders.assigned_assets_table_data') }
        elsif placeholder_path == VISIBLE_SR_ITEM_FIELDS
          { type: 'html_table', display_label: I18n.t('admin.placeholders.visible_service_item_fields') }
        elsif placeholder_path == SR_ITEM_FIELDS
          { type: 'html_table', display_label: I18n.t('admin.placeholders.service_item_fields') }
        else
          Liquid::TemplateInFormat.parse(placeholder).render(@render_hash)
        end
      end

      # Date time field resolution. Returns { 'value' => ... } (always hash for consistent template_properties format).
      def resolve_date_time_field(placeholder_value, key)
        resolved_value = resolve_placeholder_type(placeholder_value)
        return { 'value' => '' } if resolved_value.blank?

        resolved_value = apply_date_offset(key, resolved_value) if @template_key == 'field_name' && @requested_item.present?
        date_val = validate_date(resolved_value)
        return { 'value' => '' } unless date_val

        { 'value' => formated_date(Time.zone.parse(date_val), { format: :short_day_with_time_and_zone, include_year: true }) }
      end

      def resolve_to_integer(value)
        return nil if value.blank?
        Integer(value.to_s)
      rescue ArgumentError, TypeError
        nil
      end

      def resolve_to_decimal(value)
        return nil if value.blank?
        BigDecimal(value.to_s)
      rescue ArgumentError, TypeError
        nil
      end

      def scalar_resolved_value(placeholder_value)
        raw = resolve_placeholder_type(placeholder_value)
        return raw if table_placeholder?(raw) || html_placeholder?(raw)
        str = to_scalar_string(raw)
        { 'value' => (str.presence || '') }
      end

      # Lookup→text/paragraph/numeric/decimal: resolve to empty (drops are not valid scalar values).
      def to_scalar_string(value)
        return '' if value.nil?
        return '' if value.respond_to?(:source) # Liquid drop (e.g. UserDrop) from lookup placeholder
        str = value.to_s
        str.start_with?('#<') ? '' : str
      end

      def validate_date(value)
        return nil if value.blank?

        if value.is_a?(String)
          return nil if value.length <= 4
          parsed = Time.zone.parse(value) || DateTime.parse(value)
          parsed.to_date.to_s if parsed
        elsif value.is_a?(DateTime) || value.is_a?(Time)
          value.to_date.to_s
        elsif value.is_a?(Date)
          value.to_s
        else
          nil
        end
      rescue TypeError, ArgumentError
        nil
      end

      def resolve_boolean(value)
        raw = value.is_a?(Hash) ? value['value'] : value
        raw == true
      end

      def apply_date_offset(field_name, resolved_value)
        return resolved_value if @requested_item.item.blank?
        return resolved_value if field_name.blank?

        field_config = @requested_item.item.template_field_mappings[field_name]
        field_type = field_config&.dig('type')
        return resolved_value unless field_config.is_a?(Hash) && field_type == 'date_time'

        meta = field_config['meta']
        days = meta&.dig('days') || meta&.dig(:days)
        operator = meta&.dig('operator') || meta&.dig(:operator)
        return resolved_value unless days.present? && operator.present?

        parsed_date = Time.zone.parse(resolved_value.to_s)
        return resolved_value unless parsed_date

        operator_keyword = operator.to_s.downcase.split('|').first.strip
        days_int = days.to_i

        case operator_keyword
        when 'before'
          parsed_date -= days_int.days
        when 'after'
          parsed_date += days_int.days
        else
          return resolved_value
        end

        parsed_date.to_s
      end

      # Lookup field resolution. Returns { 'value' => ..., 'id' => ..., 'data_source' => ... }.
      def resolve_lookup_field(placeholder_value, key)
        form_field = @requested_item&.item&.document_template&.form&.fields&.find { |f| f.name == key }
        data_source = form_field&.field_options&.dig('data_source')

        field_config = @requested_item&.item&.template_field_mappings&.dig(key)
        if field_config.is_a?(Hash) && field_config['id'].present?
          display_value = validate_lookup_field(field_config, key)
          value = (display_value == false) ? '' : (display_value.to_s.presence || '')
          ds = field_config['data_source'] || data_source
          return { 'value' => value, 'id' => field_config['id'], 'data_source' => ds }
        end

        return { 'value' => '', 'id' => '', 'data_source' => data_source } unless placeholder_value.match?(/\A{{.*}}\z/)
        resolve_placeholder_based_lookup(placeholder_value, key, form_field)
      end

      # Dropdown field resolution. Returns { 'value' => ..., 'id' => ... } (always hash).
      def resolve_dropdown_field(placeholder_value, key)
        field_config = @requested_item&.item&.template_field_mappings&.dig(key)
        if field_config.is_a?(Hash) && field_config['id'].present?
          choice_value = validate_dropdown_field(field_config, key)
          return { 'value' => choice_value.presence || '', 'id' => field_config['id'] } if choice_value != false
        end
        { 'value' => '', 'id' => '' }
      end

      def resolve_placeholder_based_lookup(placeholder_value, key, form_field = nil)
        form_field ||= @requested_item&.item&.document_template&.form&.fields&.find { |f| f.name == key }
        data_source = form_field&.field_options&.dig('data_source')

        placeholder_path = extract_placeholder_path(placeholder_value)
        if custom_lookup_field_placeholder?(placeholder_value, placeholder_path)
          value_placeholder = placeholder_value
          id_placeholder = placeholder_value.sub(/\}\}\z/, "_id}}")
        else
          document_template = @requested_item.item.document_template
          form_field = document_template.form.fields.find { |f| f.name == key }
          return { 'value' => '', 'id' => '', 'data_source' => data_source } if form_field.blank?

          display_attribute = form_field.field_options&.dig('display_attribute')
          value_placeholder = display_attribute ? build_lookup_value_placeholder(placeholder_value, display_attribute) : placeholder_value
          id_placeholder = build_lookup_id_placeholder(value_placeholder, form_field)
          data_source = form_field.field_options&.dig('data_source')
        end
        resolved_value = resolve_placeholder_type(value_placeholder)
        resolved_id = resolve_placeholder_type(id_placeholder)
        resolved_id = resolve_requester_id_from_path(id_placeholder) if resolved_id.blank?
        { 'value' => resolved_value, 'id' => resolved_id, 'data_source' => data_source }
      end
      # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity, Cop/CopDisableFinder

      def resolve_requester_id_from_path(id_placeholder)
        id_path = extract_placeholder_path(id_placeholder)
        match = id_path.to_s.match(/\Aticket\.(requester|actual_requester)\.(.+)\z/)
        return nil unless match

        user = (match[1] == 'actual_requester') ? @service_request&.requested_for : @service_request&.requester
        attr = match[2]
        user&.respond_to?(attr) ? user.public_send(attr).to_s : nil
      end

      def custom_lookup_field_placeholder?(placeholder, placeholder_path)
        return false unless placeholder_path
        lookup_prefix = Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']
        placeholder_path.to_s.match?(/\Aticket\.#{Regexp.escape(lookup_prefix)}/)
      end

      def build_lookup_value_placeholder(placeholder_value, display_attribute)
        # Extract the path between {{ and }}
        placeholder_path = placeholder_value.match(/\{\{(.*?)\}\}/)&.captures&.first
        return placeholder_value if placeholder_path.nil?

        # Check if the path already ends with the display_attribute (with or without dot)
        return placeholder_value if placeholder_path.end_with?(".#{display_attribute}")

        placeholder_value.sub(/\}\}\z/, ".#{display_attribute}}}")
      end

      def build_lookup_id_placeholder(placeholder_value, form_field = nil)
        data_source = form_field&.field_options&.dig('data_source')&.to_i
        id_suffix = if data_source == 1
          'location_id'
                    elsif [2, 3, 5].include?(data_source)
                      'id'
                    else
                      'id'
        end

        placeholder_value.sub(/(\.\w+)?\}\}\z/, ".#{id_suffix}}}")
      end

      def validate_lookup_field(field_config, key)
        form_field = find_form_field(key)
        return false if form_field.blank?

        data_source = get_data_source(field_config, form_field)
        return false unless data_source.present? && datasource_token_exists?(data_source)

        lookup_id = field_config['id'].to_i
        return false unless valid_lookup_id?(lookup_id, form_field)

        get_lookup_value(field_config, data_source.to_i, lookup_id, form_field)
      end

      def find_form_field(key)
        @requested_item.item.document_template.form.fields.find { |f| f.name == key }
      end

      def get_data_source(field_config, form_field)
        field_config['data_source'] || form_field.field_options&.dig('data_source')
      end

      def datasource_token_exists?(data_source)
        datasource_token = (LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i] ||
                           LookupFields::Constants::ITAM_DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i])
        datasource_token.present?
      end

      def valid_lookup_id?(lookup_id, form_field)
        handler = Object.new.extend(LookupFields::HandlerMethods)
        handler.validate_lookup_field_value(form_field, lookup_id, nil, {})
      end

      def get_lookup_value(field_config, data_source, lookup_id, form_field)
        provided_value = field_config['value']
        return true if provided_value.blank?
        get_expected_display_value(lookup_id, data_source, form_field)
      end

      def validate_dropdown_field(field_config, key)
        form_field = find_form_field(key)
        return false if form_field.blank?

        choice_id = field_config['id']
        return false unless valid_dropdown_choice_id?(choice_id, form_field)

        get_dropdown_choice_value(choice_id, form_field)
      end

      def valid_dropdown_choice_id?(choice_id, form_field)
        choices = form_field.choices
        return false if choices.blank?

        expected_choice_ids = choices.map(&:id)
        expected_choice_ids.include?(choice_id)
      end

      def get_dropdown_choice_value(choice_id, form_field)
        choice = form_field.choices.find { |c| c.id == choice_id }
        choice&.value
      end

      def table_placeholder?(value)
        value.is_a?(Hash) && (value['type'] || value[:type]) == 'table'
      end

      def html_placeholder?(value)
        value.is_a?(Hash) && (value['type'] || value[:type]) == 'html_table'
      end

      # Formatting and utility methods
      def numeric_field?(field_type)
        %w[number decimal].include?(field_type.to_s)
      end

      def checkbox_value?(value)
        value == true || value == false || value.to_s.casecmp('true').zero? || value.to_s.casecmp('false').zero?
      end
    end
  end
end
