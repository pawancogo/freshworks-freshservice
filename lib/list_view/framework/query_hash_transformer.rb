# frozen_string_literal: true

module ListView
  module Framework
    # Generic query hash transformer
    # Handles transformation between UI format and DB format
    # Supports nested structures including:
    # - Grouping conditions (basic-filters, advanced-filters)
    # - Nested fields within conditions (nested_fields)
    class QueryHashTransformer
      include Itil::LookupMethods
      include AdvancedFilterNormalizer

      attr_reader :query_hash, :meta, :current_context, :entity_config, :advanced

      def initialize(query_hash, entity_config, current_context = Account.current, advanced = false)
        @advanced = advanced

        if advanced
          # Advanced format: { "all": [...], "any": [...] }
          @query_hash = normalize_advanced_hash(query_hash)
        else
          # Basic format: [...]
          @query_hash = Array.wrap(query_hash).map do |q|
            q = q.to_unsafe_h if q.respond_to?(:to_unsafe_h)
            q.transform_keys(&:to_s)
          end
        end
        @meta = {}
        @current_context = current_context
        @entity_config = entity_config
      end

      # Transform to presentable format (for API responses)
      def to_json
        @format = :presentable
        if advanced
          {
            query_hash: transform_advanced_hash,
            meta: meta
          }
        else
          {
            query_hash: Array.wrap(query_hash).filter_map { |query| transform_query(query) },
            meta: meta
          }
        end
      end

      # Transform to system format (for DB storage)
      def to_system_format
        @format = :system
        if advanced
          transform_advanced_hash
        else
          Array.wrap(query_hash).filter_map { |query| transform_query(query) }
        end
      end

      private

      def transform_query(query)
        # Build result with string keys so output is consistent (query may have symbol keys from DB)
        result = {}
        result['condition'] = query['condition'] || query[:condition]
        result['operator'] = query['operator'] || query[:operator]
        result['value'] = transform_value(query)
        result['type'] = 'default' # UI expects it
        result['datasource'] = query['datasource'] || query[:datasource] if (query['datasource'] || query[:datasource]).present?
        result['options'] = query['options'] || query[:options] if (query['options'] || query[:options]).present?
        result.except!('type') if system_format?
        result
      end

      # Date range operators (entity date_fields + custom field is_in_the_range)
      DATE_RANGE_OPERATORS = %w[with_in is_between is_in_the_range].freeze

      # Operators that don't require a value; preserve null in request/response
      VALUE_OPTIONAL_OPERATORS = %w[is_empty is_not_empty].freeze

      def transform_value(query)
        return formatted_date_fields(query) if date_field?(query) || date_range_value?(query)
        system_format? ? transform_value_to_system(query) : transform_value_to_presentable(query)
      end

      # Check if field is a date field (entity-level)
      def date_field?(query)
        field_name = query['condition'] || query[:condition]
        return false unless field_name

        entity_config.date_fields.include?(field_name) &&
          (query['operator'] || query[:operator]).to_s.in?(%w[with_in is_between])
      end

      # Check if value is a date range (Hash with from/to or stored "date - date" string)
      def date_range_value?(query)
        op = (query['operator'] || query[:operator]).to_s
        return false unless DATE_RANGE_OPERATORS.include?(op)

        value_is_date_range?(query['value'] || query[:value])
      end

      def value_is_date_range?(val)
        return true if val.is_a?(Hash) && (val['from'] || val[:from]).present? && (val['to'] || val[:to]).present?
        return true if val.is_a?(String) && val.include?(' - ')

        false
      end

      # Format date fields (entity + custom field date ranges)
      # Stores raw from/to strings so response round-trips the same format as payload (no timezone/format change).
      def formatted_date_fields(query)
        val = query['value'] || query[:value]
        system_format? ? format_date_value_to_system(val) : format_date_value_to_presentable(val)
      end

      def format_date_value_to_system(val)
        return val unless val.is_a?(Hash)

        from_val = val['from'] || val[:from]
        to_val = val['to'] || val[:to]
        "#{from_val} - #{to_val}"
      end

      def format_date_value_to_presentable(val)
        return val unless val.is_a?(String) && val.include?(' - ')

        from_str, to_str = val.split(' - ', 2).map(&:strip)
        from_out = from_str.include?('T') ? from_str : format_time_to_iso(from_str)
        to_out = to_str.include?('T') ? to_str : format_time_to_iso(to_str)
        { from: from_out, to: to_out }
      end

      def format_time(time)
        parsed = Time.zone.parse(time)
        system_format? ? parsed.strftime('%d %b %Y') : parsed.iso8601
      end

      # For legacy "dd Mon yyyy" stored values only
      def format_time_to_iso(time)
        Time.zone.parse(time).iso8601
      end

      # Transform value to presentable format (DB -> UI)
      def transform_value_to_presentable(query)
        operator = query['operator'] || query[:operator]
        value = query['value'] || query[:value]

        return nil if value.blank? && value_optional_operator?(operator)
        return value if [true, false].include?(value)

        result = try_presentable_autocomplete(query, value)
        return result if result

        return try_presentable_array_value(operator, value) if array_valued_operator?(operator)

        value
      end

      def try_presentable_autocomplete(query, value)
        return unless autocomplete_field?(query)

        result = presentable_autocomplete_from_hash(query, value)
        return result if result
        result = presentable_autocomplete_from_json_string(query, value)
        return result if result
        result = presentable_autocomplete_from_json_array(query, value)
        return result if result
        result = presentable_autocomplete_from_corrupted_array(query, value)
        return result if result

        presentable_autocomplete_ids(query, value)
      end

      def presentable_autocomplete_from_hash(query, value)
        return unless value.is_a?(Hash) || value.is_a?(ActionController::Parameters)

        presentable = value.respond_to?(:to_unsafe_h) ? value.to_unsafe_h : value.stringify_keys
        presentable = autocomplete_presentable_with_value_key(presentable)
        query['value'] = presentable
        construct_meta(query, [presentable['id'].to_s])
        presentable
      end

      def presentable_autocomplete_from_json_string(query, value)
        return unless value.is_a?(String) && value.strip.start_with?('{')

        parsed = parse_autocomplete_json_value(value)
        return unless parsed

        query['value'] = parsed
        construct_meta(query, [parsed['id'].to_s])
        parsed
      end

      def presentable_autocomplete_from_json_array(query, value)
        return unless value.is_a?(String) && value.strip.start_with?('[')

        parsed = parse_json_array_value(value)
        return unless parsed

        query['value'] = parsed
        construct_meta(query, parsed.map { |p| p['id'].to_s })
        parsed
      end

      def presentable_autocomplete_from_corrupted_array(query, value)
        return unless value.is_a?(Array) && value.size >= 2 && value.all? { |v| v.is_a?(String) }

        recovered = parse_autocomplete_value_from_corrupted_array(value)
        return unless recovered

        query['value'] = recovered
        construct_meta(query, [recovered['id'].to_s])
        recovered
      end

      def presentable_autocomplete_ids(query, value)
        ids = value.is_a?(String) ? value.split(',') : Array.wrap(value)
        query['value'] = ids
        field = query['condition'] || query[:condition]
        return ids if should_return_raw_ids?(field)

        construct_meta(query)
        if field.present? && meta[field].is_a?(Array) && meta[field].any?
          presentable_value = meta[field].map { |h| autocomplete_presentable_with_value_key(h) }
          query['value'] = presentable_value
          return presentable_value
        end
        ids
      end

      def try_presentable_array_value(operator, value)
        return unless array_valued_operator?(operator)

        parsed = (value.is_a?(String) && value.strip.start_with?('[')) ? parse_json_array_value(value) : nil
        return parsed if parsed
        return value.split(',') if value.is_a?(String)

        Array(value)
      end

      # Transform value to system format (UI -> DB)
      def transform_value_to_system(query)
        val = query['value'] || query[:value]
        operator = query['operator'] || query[:operator]

        return nil if val.nil? && value_optional_operator?(operator)
        return val if [true, false].include?(val)

        result = try_system_autocomplete(query, val)
        return result if result

        return try_system_array_value(operator, val) if array_valued_operator?(operator)

        val.is_a?(Array) ? val.join(',') : val.to_s
      end

      def try_system_autocomplete(query, val)
        return unless autocomplete_field?(query)

        return system_autocomplete_single_object(val) if val.is_a?(Hash) || val.is_a?(ActionController::Parameters)

        system_autocomplete_array(val)
      end

      def system_autocomplete_single_object(val)
        stored = autocomplete_object_for_storage(val)
        return stored.to_json if stored.present?

        (val['id'] || val[:id]).to_s
      end

      def system_autocomplete_array(val)
        arr = Array.wrap(val)
        return store_array_of_objects_as_json(arr) if array_of_autocomplete_objects?(arr)

        ids = arr.map { |v| extract_id_from_autocomplete_item(v) }
        ids.join(',')
      end

      def extract_id_from_autocomplete_item(item)
        return (item['id'] || item[:id]).to_s if item.is_a?(Hash)
        return item[:id].to_s if item.is_a?(ActionController::Parameters)

        item.to_s
      end

      def try_system_array_value(operator, val)
        return unless array_valued_operator?(operator)

        return store_array_of_objects_as_json(val) if val.is_a?(Array) && array_of_autocomplete_objects?(val)
        return Array.wrap(val).map(&:to_s) if val.is_a?(Array)
        return val.split(',').map(&:strip) if val.is_a?(String)

        nil
      end

      def value_optional_operator?(operator)
        VALUE_OPTIONAL_OPERATORS.include?(operator.to_s)
      end

      # True if array contains hashes with id (autocomplete/lookup objects)
      def array_of_autocomplete_objects?(arr)
        return false if arr.blank?
        arr.all? { |v| v.is_a?(Hash) || v.is_a?(ActionController::Parameters) } &&
          arr.any? { |v| (v['id'] || v[:id]).present? }
      end

      # Store array of objects exactly as payload (preserve "label" or "value" key so response matches request)
      def store_array_of_objects_as_json(arr)
        stored = arr.map do |v|
          h = v.is_a?(ActionController::Parameters) ? v.to_h.stringify_keys : v.stringify_keys
          out = { 'id' => (h['id'] || h[:id]).to_s }
          out['label'] = (h['label'] || h[:label]).to_s if h.key?('label') || h.key?(:label)
          out['value'] = (h['value'] || h[:value]).to_s if h.key?('value') || h.key?(:value)
          out
        end
        stored.to_json
      end

      # Parse JSON array and return objects exactly as stored (same keys as payload: label and/or value)
      def parse_json_array_value(str)
        parsed = JSON.parse(str)
        return nil unless parsed.is_a?(Array) && parsed.any?
        return nil unless parsed.all? { |p| p.is_a?(Hash) && p['id'].present? }
        parsed.map do |p|
          out = { 'id' => p['id'].to_s }
          out['label'] = p['label'].to_s if p.key?('label')
          out['value'] = p['value'].to_s if p.key?('value')
          out
        end
      rescue JSON::ParserError, TypeError
        nil
      end

      # Parse autocomplete value stored as JSON; return with same keys as stored (label or value) so response matches request
      def parse_autocomplete_json_value(str)
        parsed = JSON.parse(str)
        return nil unless parsed.is_a?(Hash) && parsed['id'].present?

        out = { 'id' => parsed['id'].to_s }
        out['label'] = parsed['label'].to_s if parsed.key?('label')
        out['value'] = parsed['value'].to_s if parsed.key?('value')
        out
      rescue JSON::ParserError, TypeError
        nil
      end

      # Build hash for storage preserving the display key from payload (label or value only)
      def autocomplete_object_for_storage(obj)
        h = obj.is_a?(ActionController::Parameters) ? obj.to_h.stringify_keys : obj.stringify_keys
        id = (h['id'] || h[:id]).to_s
        return nil if id.blank?

        out = { 'id' => id }
        display = (h['label'] || h['value'] || h[:label] || h[:value]).to_s.presence || id
        set_autocomplete_display_keys!(out, h, display)
        out
      end

      def set_autocomplete_display_keys!(out, hash, display)
        out['label'] = display if hash.key?('label') || hash.key?(:label)
        out['value'] = display if hash.key?('value') || hash.key?(:value)
      end

      # Extract id and label from autocomplete object (accepts both "label" and "value" as display key)
      def autocomplete_id_and_label(obj)
        id = obj.is_a?(ActionController::Parameters) ? obj[:id] : (obj['id'] || obj[:id])
        label = obj.is_a?(ActionController::Parameters) ? (obj[:label] || obj[:value]) : (obj['label'] || obj['value'])
        [id, label.to_s.presence || id.to_s]
      end

      # Preserve autocomplete hash keys (label or value) as-is; only ensure string keys
      def autocomplete_presentable_with_value_key(hash)
        return hash unless hash.is_a?(Hash)
        hash.stringify_keys
      end

      # Recover { id, value } from array that was stored by mistake (Array(hash) -> stringified pairs)
      def parse_autocomplete_value_from_corrupted_array(arr)
        str = Array.wrap(arr).join(',')
        id = str[/"id"\s*,\s*"([^"]+)"/, 1]
        return nil if id.blank?

        display = str[/"label"\s*,\s*"([^"]+)"/, 1] || str[/"value"\s*,\s*"([^"]+)"/, 1]
        { 'id' => id, 'value' => display.presence || id }
      end

      # Check if field is autocomplete
      def autocomplete_field?(query)
        field_name = query['condition'] || query[:condition]
        return false unless field_name

        entity_config.autocomplete_fields.include?(field_name)
      end

      # Operators whose value is stored as comma-separated string and returned as array (round-trip ["1"] -> "1" -> ["1"])
      def array_valued_operator?(operator)
        %w[is_in is_not_in due_by_op].include?(operator)
      end

      def presentable_format?
        @format == :presentable
      end

      def system_format?
        @format == :system
      end

      # Construct meta for autocomplete fields
      # @param query [Hash] condition hash (query['value'] may be String, Array, or Hash)
      # @param ids [Array, nil] optional list of ids; when value is a Hash we pass ids to avoid Array(hash) corruption
      def construct_meta(query, ids = nil)
        ids ||= query['value'].is_a?(String) ? query['value'].split(',') : Array.wrap(query['value']).map { |v| v.is_a?(Hash) ? v['id'].to_s : v.to_s }
        field = sanitize_condition_param(query['condition'])

        # Handle different field types for meta construction
        case field
        when 'assignee_id'
          construct_user_meta(field, ids)
        when 'journey_request_id'
          construct_journey_request_meta(field, ids)
        when 'journey_config_id', 'journey_request_journey_id'
          construct_journey_config_meta(field, ids)
        when 'activity_id'
          construct_activity_config_meta(field, ids)
        else
          # Generic user field handling (requester_id, requested_for_id, owner_id, etc.)
          construct_user_meta(field, ids) if field.end_with?('_id')
        end
      end

      # Check if field should return raw IDs instead of enriched {id, value} objects
      # Default: false (all autocomplete fields return enriched objects)
      # Exception: fields listed in entity_config.raw_id_fields return raw IDs
      def should_return_raw_ids?(field)
        return false if entity_config.nil?

        raw_id_fields = entity_config.raw_id_fields
        return false if raw_id_fields.blank?

        raw_id_fields.include?(field)
      end

      # Construct user meta with {id, value, deleted} format for v2 endpoints
      # - id: user ID as string
      # - value: user name (for display)
      # - deleted: whether user is deleted (for visual indication in FE)
      def construct_user_meta(field, ids)
        replace_with_current_user_id(ids)
        users = Account.current.all_users.name_only.select(:deleted).where(id: ids)
        meta[field] = users.map { |u| { 'id' => u.id.to_s, 'value' => u.name.to_s, 'deleted' => u.deleted } }
      end

      # Construct journey request meta
      def construct_journey_request_meta(field, ids)
        # Fetch journey request names if needed
        # meta[field] = ... (implement if UI needs it)
      end

      # Construct journey config meta (id + value for autocomplete display; "value" matches request format)
      def construct_journey_config_meta(field, ids)
        return if ids.blank?

        configs = JourneyConfig.build(ids)
        meta[field] = configs.map { |c| { 'id' => c.id.to_s, 'value' => (c.name || c.title).to_s } }
      end

      # Construct activity config meta
      def construct_activity_config_meta(field, ids)
        # Fetch activity config names if needed
        # meta[field] = ... (implement if UI needs it)
      end

      # Replace '0' placeholder with current user ID (used when fetching user meta)
      def replace_with_current_user_id(ids)
        ids.map! { |id| (id == '0') ? User.current.id.to_s : id } if ids.include?('0')
      end

      # Sanitize condition param (placeholder for any field name transformations)
      def sanitize_condition_param(condition)
        condition # passthrough - can add field name mapping here if needed
      end

      # Transform advanced hash (with 'all' and 'any' keys)
      # Recursively handles nested structures
      def transform_advanced_hash
        transform_nested_structure(query_hash)
      end

      # Recursively transform a nested structure with 'all' and/or 'any' keys
      # Only includes keys that are present in the hash (no empty all/any)
      # @param hash [Hash] Hash containing 'all' and/or 'any' arrays
      # @return [Hash] Transformed hash
      def transform_nested_structure(hash)
        result = {}
        result['all'] = hash['all'].filter_map { |query| transform_condition(query) } if hash.key?('all')
        result['any'] = hash['any'].filter_map { |query| transform_condition(query) } if hash.key?('any')
        result
      end

      # Transform a single condition (may be grouping, nested_fields, or regular)
      # @param query [Hash] Condition to transform
      # @return [Hash] Transformed condition
      def transform_condition(query)
        # Handle grouping conditions (basic-filters, advanced-filters)
        if grouping_condition?(query)
          transform_grouping_condition(query)
        # Handle conditions with nested_fields
        elsif query['nested_fields'].present?
          transform_condition_with_nested_fields(query)
        else
          transform_query(query)
        end
      end

      # Transform a grouping condition (basic-filters, advanced-filters)
      # @param condition [Hash] Grouping condition to transform
      # @return [Hash] Transformed grouping condition
      def transform_grouping_condition(condition)
        result = { 'condition' => condition['condition'] }
        result['all'] = condition['all'].filter_map { |q| transform_condition(q) } if condition['all'].present?
        result['any'] = condition['any'].filter_map { |q| transform_condition(q) } if condition['any'].present?
        result
      end

      # Transform a condition that has nested_fields
      # @param query [Hash] Condition with nested_fields
      # @return [Hash] Transformed condition with nested_fields
      def transform_condition_with_nested_fields(query)
        # Transform the parent condition (without nested_fields)
        result = transform_query(query.except('nested_fields'))

        # Transform nested_fields structure
        nested = query['nested_fields']
        result['nested_fields'] = transform_nested_structure(nested) if nested.present?
        result
      end
    end
  end
end
