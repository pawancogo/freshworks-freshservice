# frozen_string_literal: true

module Workflow
  module Evaluators
    module Helpers
      include ::Workflow::FunctionalNodesUtil
      include ::Inherits::Record::ServiceMethods
      include ::Itil::BusinessObject::Helpers
      include ::Workflow::RangeQueryHelper
      include ::Concerns::WorkflowNodeLogging

      # Fields that return collection of active recored
      COLLECTION_FEILDS = {
        requested_catalog_items: :item_id
      }

      # Fields that return a active recored
      ACTIVE_RECORD_FIELDS = {
        location: :id
      }

      # For reqester fields we need to match id
      REQUESTER_FIELDS = {
        name: :id,
        email: :id
      }

      # Decimal type support
      DECIMAL_FIELDS = [:cost]

      CUSTOM_ITAM_READER_TYPE = [:inventory_assets, :inventory_devices, :inventory_resources]
      CUSTOM_READER_TYPE = [:assets] + CUSTOM_ITAM_READER_TYPE

      ORC_WEB_EXP = %w(orchestration webrequest expression)

      MOD_FIELDS_ARR = %w(ticket_fields problem_fields change_fields release_fields)

      DYNAMIC_PLACEHOLDER_FIELDS = %w(TEXT NUMBER)

      ASSET_DATE_FIELDS = ['end_of_life']

      def filter_query(conditions, evaluate_on, field_hash, evaluate_type = nil, sub_level_nil_check = true, wf_node = nil)
        return {} if conditions.blank?
        query = {}
        conditions.each do |condition|
          condition = condition.with_indifferent_access
          next unless condition[:name].in?(field_hash)
          if NON_FIELD_TYPE_NODES.include?(condition[:parent_type])
            handle_non_field_type_node(condition, evaluate_on, query)
          else
            query.merge!(reader_filter_query(condition, evaluate_on, field_hash, query, evaluate_type, sub_level_nil_check, wf_node))
          end
        end
        log_query(query)
        query
      end

      def handle_non_field_type_node(condition, evaluate_on, query)
        data = retrieve_node_context(evaluate_on)
        parent_node_id = condition[:parent_node_id].to_s
        Rails.logger.info "data[#{parent_node_id}] is nil in filter_query for parent_type #{condition[:parent_type]}" if data[parent_node_id].nil?
        case condition[:parent_type]
        when 'parser'
          handle_parser_parent_type(condition, data, query)
        when 'orchestration', 'webrequest', 'expression'
          handle_orchestration_parent_type(condition, data, query)
        when 'reader'
          handle_reader_parent_type(condition, data, query)
        when 'subflow', 'input', 'output'
          handle_subflow_parent_type(condition, data, query)
        end
      end

      def handle_parser_parent_type(condition, data, query)
        node_value = data[condition[:parent_node_id].to_s]
        column_name = condition[:value].split('.')
        query[condition[:name]] = node_value.resolve_path(column_name) if node_value.is_a?(JsonDrop)
      end

      def handle_orchestration_parent_type(condition, data, query)
        query[condition[:name]] = data[condition[:parent_node_id].to_s]&.dig(*condition[:value].split('.'))
      end

      def handle_reader_parent_type(condition, data, query)
        query[condition[:name]] = data[condition[:parent_node_id].to_s]&.dig(condition[:value])
      end

      def handle_subflow_parent_type(condition, data, query)
        if nested_rules_condition?(condition)
          # Validate that condition[:value] is a string and has the expected format
          return unless condition[:value].is_a?(String) && condition[:value].include?('.')
          value_parts = condition[:value].split('.')
          return if value_parts.length < 2
          base_condition = value_parts[0]
          level_one_key = value_parts[1]
          parent_value = data[condition[:parent_node_id].to_s]
          query[condition[:name]] = parent_value&.dig(base_condition, level_one_key)
          # Add nil safety check for nested_rules
          return unless condition[:nested_rules].is_a?(Array)
          condition[:nested_rules].each do |nested_rule|
            next unless nested_rule.is_a?(Hash)
            nested_rule = nested_rule.with_indifferent_access
            query[nested_rule[:name]] = parent_value&.dig(base_condition, nested_rule[:name])
          end
        else
          condition_value = data[condition[:parent_node_id].to_s]&.dig(condition[:value])
          # Special handling for object fields
          condition_value = condition_value.is_a?(Hash) ? (condition_value.dig("id") || condition_value.dig("bo_display_id")) : condition_value
          query[condition[:name]] = condition_value
        end
      end

      def log_query(query)
        query.each do |key, value|
          Rails.logger.info "Query Filter condition LHS: #{key} and RHS: #{value}"
        end
      end

      def fetch_record(lego_entity, filter, sort_by_column, sort_order)
        ur = ::Utils::Retry
        ctx = ur.try_with_backoff!(
          calc_next_wait: ur::BACKOFF_DECORRELATED_JITTER.call(),
          retry_condition: ur::RETRY_ON_EXCEPTION_LIST.call(exceptions: Lego::Errors::ServiceUnavailableOrDownError)
        ) do |_c|
          Lego::LegoRecord.where(lego_entity, filter, {'sort_field': sort_by_column, 'sort_order': sort_order})
        end
        lego_record = ctx[:result]
        return nil if lego_record.is_a?(Hash)
        lego_record.data.present? ? lego_record.data.map(&:data) : lego_record.data
      end

      def load_entity(lego_entity_id)
        newrelic_begin_rescue do
          ur = ::Utils::Retry
          ctx = ur.try_with_backoff!(
            calc_next_wait: ur::BACKOFF_DECORRELATED_JITTER.call(),
            retry_condition: ur::RETRY_ON_EXCEPTION_LIST.call(exceptions: Lego::Errors::ServiceUnavailableOrDownError)
          ) do |_c|
            Lego::LegoEntity.find(lego_entity_id)
          end
          return ctx[:result]
        end
        false
      end

      def change_dropdown_filter_query(conditions, filter, lego_entity)
        return unless Account.current.co_lookup_field_type?
        enum_fields, lookup_fields = get_field_options(lego_entity)
        conditions.each do |cond|
          update_filter_for_condition(cond, filter, enum_fields, lookup_fields)
        end
      end

      def change_dropdown_filter_query_for_subflow(conditions, filter, lego_entity)
        return unless Account.current.er_wf_loop_node?
        custom_dd_fields = get_custom_dd_field_options(lego_entity)
        conditions.each do |cond|
          update_filter_for_condition(cond, filter, {}, {}, custom_dd_fields)
        end
      end

      def reader_filter_query(condition, evaluate_on, field_hash, query, evaluate_type = nil, sub_level_nil_check = true, wf_node = nil)
        decode_node(condition, evaluate_on)
        name_attr = condition[:name]
        value_attr = condition[:value]
        handle_dynamic_placeholder(condition, evaluate_on, field_hash, evaluate_type)
        condition_type = get_condition_type(condition, field_hash, evaluate_type, wf_node)
        dispatch_condition_handler(condition_type, condition, field_hash, query, name_attr, value_attr, sub_level_nil_check)
        query
      end

      private

      def dispatch_condition_handler(condition_type, condition, field_hash, query, name_attr, value_attr, sub_level_nil_check)
        handler_map = {
          date: -> { handle_date_field_condition(condition, field_hash, query) },
          asset_service_request: -> { handle_sr_asset_service_request_field(condition, query) },
          asset_mod: -> { handle_sr_asset_mod_field(condition, query) },
          asset_option: -> { handle_sr_asset_option_field(condition, query, name_attr, value_attr) },
          number: -> { handle_number_field_condition(condition, query, name_attr) },
          auto_complete: -> { handle_auto_complete_field_condition(condition, query, name_attr) }
        }
        return handler_map[condition_type].call if handler_map.key?(condition_type)
        if condition_type == :nested_rules
          query.merge!(filter_nested_query(condition, field_hash[name_attr], query, sub_level_nil_check))
          return
        elsif condition_type == :array_of_hashes
          if field_hash[name_attr] == FIELD_TYPES[:text] # for text fields
            query[name_attr] = condition[:value].map { |option| option[:name] }
          else
            error_message = "Customer with Account #{Account.current.id} misconfiguration: Reader node contains multi-select custom fields (array of hashes) which are not supported. value_attr: #{value_attr.inspect}"
            Rails.logger.info(error_message)
            raise Workflow::Exceptions::Reader::InvalidConfiguration.new(error_message)
          end
        else
          query[name_attr] = condition[:value]&.is_a?(Array) ? condition[:value] : condition[:value]&.to_s
        end
        query
      end

      def get_field_options(lego_entity)
        enum_fields = {}
        lookup_fields = {}
        lego_entity.fields.each do |field|
          enum_fields[field.name] = field.field_options if field.type.eql?(FIELD_TYPES[:dropdown])
          lookup_fields[field.name] = field.related_entity_id if field.type.eql?(FIELD_TYPES[:relationship]) && field.field_options.key?('custom_object_id')
        end
        [enum_fields, lookup_fields]
      end

      def get_custom_dd_field_options(lego_entity)
        custom_dd_fields = {}
        lego_entity.fields.each do |field|
          custom_dd_fields[field.name] = field.field_options if field.type.eql?(FIELD_TYPES[:auto_complete]) && field.field_options.dig('field_type').present? && [FIELD_OPTIONS_FIELD_TYPE[:drop_down], FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]].include?(field.field_options.dig('field_type').to_i)
        end
        custom_dd_fields
      end

      def update_filter_for_condition(cond, filter, enum_fields = {}, lookup_fields = {}, custom_dd_fields = {})
        bo_field_name = cond[:name]
        if enum_fields.key?(bo_field_name)
          update_enum_filter(filter, bo_field_name, enum_fields[bo_field_name])
        elsif Account.current.er_wf_loop_node? && %w(input output subflow).include?(cond[:parent_type]) && custom_dd_fields.key?(bo_field_name)
          update_custom_dd_filter(filter, bo_field_name, custom_dd_fields[bo_field_name])
        elsif lookup_fields.key?(bo_field_name)
          update_lookup_filter(filter, bo_field_name, lookup_fields[bo_field_name])
        end
      end

      def update_enum_filter(filter, field_name, field_options)
        evaluate_on_value = filter[field_name]
        enum_value = enum_dropdown_values(field_options, evaluate_on_value, 'value')
        filter[field_name] = enum_value
      end

      def update_custom_dd_filter(filter, field_name, field_options)
        evaluate_on_value = filter[field_name]
        custom_dd_value = custom_dd_dropdown_values(field_options, evaluate_on_value, 'id')
        filter[field_name] = custom_dd_value
      end

      def update_lookup_filter(filter, field_name, related_entity_id)
        evaluate_on_value = filter[field_name].to_i
        lookup_record = load_record_by_display_id(related_entity_id, evaluate_on_value)
        filter[field_name] = lookup_record.id if lookup_record.present?
      end

      def handle_dynamic_placeholder(condition, evaluate_on, field_hash, evaluate_type)
        return unless DYNAMIC_PLACEHOLDER_FIELDS.include?(field_hash[condition[:name]]) && condition[:value].is_a?(String)
        resolve_dynamic_placeholder(condition, evaluate_on, field_hash, evaluate_type)
      end

      def resolve_dynamic_placeholder(condition, evaluate_on, field_hash, evaluate_type)
        condition[:field_type] = field_hash[condition[:name]]
        condition[:evaluate_type] = evaluate_type
        condition[:value] = resolve_placeholder(evaluate_on, condition)
        condition.delete(:field_type) # to handle decode node get_value
        condition.delete(:evaluate_type)
        return condition
      end

      def date_field_condition?(condition, field_hash)
        condition[:value].present? && (field_hash[condition[:name]] == FIELD_TYPES[:date] || field_hash[condition[:name]] == FIELD_TYPES[:date_time])
      end

      def handle_date_field_condition(condition, field_hash, query)
        set_lego_query_context(condition, field_hash[condition[:name]])
        query.merge!(lego_query_for_date_and_date_time_field)
      end

      def sr_asset_service_request_field?(condition, evaluate_type)
        condition[:value].present? && evaluate_type == 'assets' && condition[:parent_value] == 'service_request_fields'
      end

      def handle_sr_asset_service_request_field(condition, query)
        name_attr = condition[:name]
        value_attr = condition[:value]
        if name_attr.eql?('display_id') || name_attr.eql?('name')
          query_key = FIELD_NAME_MAPPER[name_attr] || name_attr
          if Account.current.er_wf_sep_observability?
            if value_attr.is_a?(Array)
              query[query_key] = value_attr.map { |e| e[query_key.to_sym] }
            elsif value_attr.is_a?(Hash)
              query[query_key] = value_attr[query_key.to_sym]
            else
              query[query_key] = value_attr
            end
          else
            query[query_key] = (value_attr.is_a?(Array) ? value_attr.map { |e| e[query_key.to_sym] } : value_attr[query_key.to_sym])
          end
        else
          query[name_attr] = value_attr
        end
      end

      def sr_asset_mod_field?(condition, evaluate_type)
        condition[:value].present? && evaluate_type == 'assets' && MOD_FIELDS_ARR.include?(condition[:parent_value])
      end

      def handle_sr_asset_mod_field(condition, query)
        name_attr = condition[:name]
        query_key = FIELD_NAME_MAPPER[name_attr] || name_attr
        query[query_key] = condition[:value]
      end

      def sr_asset_option_field?(condition, evaluate_type, name_attr, value_attr)
        condition[:value].present? && evaluate_type.eql?('assets') && (name_attr.eql?('display_id') || name_attr.eql?('name'))
      end

      def handle_sr_asset_option_field(condition, query, name_attr, value_attr)
        # :nocov:
        query_key = (name_attr.eql?('display_id') && (value_attr.is_a?(String) && (value_attr =~ /^{{ticket.ri_(\d+)_(.*)}}/))) ? 'id' : name_attr
        query[query_key] = condition[:value].is_a?(String) ? condition[:value].split(',')&.map(&:strip) : condition[:value]
        # :nocov:
      end

      def number_field_condition?(condition, field_hash, name_attr)
        condition[:value].present? && field_hash[name_attr] == FIELD_TYPES[:number]
      end

      def handle_number_field_condition(condition, query, name_attr)
        if condition[:value].is_a?(Hash)
          query[name_attr] = condition.dig(:value, :id)
        # Array values are supported for multi-select custom fields in loop node.
        # When removing this flag, we need to modify the automation expectation as well.
        elsif Account.current.er_wf_loop_node? && condition[:value].is_a?(Array)
          query[name_attr] = condition[:value].map(&:to_i)
        elsif condition[:value].respond_to?(:to_i)
          query[name_attr] = condition[:value].to_i
        else
          raise Workflow::Exceptions::Reader::InvalidConfiguration, "Invalid value type for number field: #{condition[:value].class.name}"
        end
      end

      def auto_complete_field_condition?(condition, field_hash, name_attr)
        condition[:value].present? && field_hash[name_attr] == FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
      end

      def handle_auto_complete_field_condition(condition, query, name_attr)
        query[name_attr] = condition[:value]
      end

      def nested_rules_condition?(condition)
        condition[:nested_rules].present?
      end

      def array_of_hashes_condition?(condition, wf_node)
        wf_node&.in?(Workflow::WORKFLOW_CONSTANTS[:reader]) && Account.current.er_wf_sep_observability? && condition[:value].is_a?(Array) && condition[:value].first.is_a?(Hash)
      end

      def get_condition_type(condition, field_hash, evaluate_type, wf_node = nil)
        name_attr = condition[:name]
        value_attr = condition[:value]
        case
        when date_field_condition?(condition, field_hash)
          :date
        when sr_asset_service_request_field?(condition, evaluate_type)
          :asset_service_request
        when sr_asset_mod_field?(condition, evaluate_type)
          :asset_mod
        when sr_asset_option_field?(condition, evaluate_type, name_attr, value_attr)
          :asset_option
        when number_field_condition?(condition, field_hash, name_attr)
          :number
        when auto_complete_field_condition?(condition, field_hash, name_attr)
          :auto_complete
        when nested_rules_condition?(condition)
          :nested_rules
        when array_of_hashes_condition?(condition, wf_node)
          :array_of_hashes
        else
          :default
        end
      end

      # Sanitizes filter conditions for asset queries, separating standard
      # key-value filters from range-based SQL conditions. This is done by
      # partitioning the hash, which is more efficient than iterating over keys.
      # @param filter [Hash] The filter hash.
      # @return [Array] A tuple containing the sanitized filter hash and an
      #   array for the SQL conditions.
      def sanitize_asset_filter_condition(filter)
        regex = /\[lt\]|\[gt\]|\[lte\]|\[gte\]/
        range_conditions, standard_conditions = filter.partition { |key, _| key.match?(regex) }
        sanitized_filter = standard_conditions.to_h
        return [sanitized_filter, []] if range_conditions.empty?
        sql_parts = []
        sql_values = []
        range_conditions.each do |key, value|
          sql_parts << key.gsub(regex, "[gt]" => " > ?", "[lt]" => " < ?", "[gte]" => " >= ?", "[lte]" => " <= ?")
          sql_values << value
        end
        sanitized_filter_condition = [sql_parts.join(' AND ')] + sql_values
        [sanitized_filter, sanitized_filter_condition]
      end

      # Parses date attributes for asset fields, formatting them for output.
      # @param asset_attributes [Hash] The asset attributes hash.
      def parse_asset_date_attributes(asset_attributes)
        ASSET_DATE_FIELDS.each do |field|
          field_value = asset_attributes[field]
          next if field_value.blank? || !field_value.respond_to?(:strftime)
          asset_attributes[field] = field_value.strftime(Account.current.date_type(:short_day_separated))
          asset_attributes["#{field}_iso"] = field_value.iso8601
        end
      end

      def log_blank_filters(filter, lego_entity)
        found_blank = false
        filter.each do |key, value|
          if value.blank? && value.is_a?(Array)
            found_blank = true
            Rails.logger.info("Multi select used with empty filter found: Account ID::#{curr_account.id} key=#{key}, raw_value=#{value.inspect} for lego_entity=#{lego_entity}")
          end
        end
        found_blank
      end

      def custom_eval(evaluate_on, node)
        entity = evaluate_on
        task_evalution = entity.is_a?(Itil::ItTask)
        evaluate_on = evaluate_on.taskable if task_evalution
        case node[:parent_value].to_sym
        when :requester_fields
          evaluate_on.requester
        when :service_request_fields
          if node.key?(:sr_fields)
            evaluate_on.requested_catalog_items.includes(:item).find_by(item_id: node[:item_id])
          else
            (node[:value].to_sym != :requested_for) ? evaluate_on.requested_catalog_items.first : evaluate_on
          end
        when :requested_for_fields
          evaluate_on.requested_for_user
        else
          return evaluate_on if MOD_FIELDS_ARR.include?(node[:parent_value]) && task_evalution
          entity
        end
      end

      def get_value(evaluate_on, field, field_type = nil)
        val = nil
        if evaluate_on.present?
          field = field.to_sym
          field = COLLECTION_FEILDS[field] if field.in?(COLLECTION_FEILDS)
          if evaluate_on.class.name.to_sym == :User && field.in?(REQUESTER_FIELDS)
            val = evaluate_on.safe_send(:id)
          elsif lookup_field?(evaluate_on, field)
            # :nocov:
            val = evaluate_on.field_value(field.to_s)
            val = val.is_a?(Array) ? val.map { |obj| obj[:id] } : val&.dig(:id)
            # :nocov:
          else
            val = fetch_value(evaluate_on, field)
          end
          return val if val.blank?
          val = val.safe_send(ACTIVE_RECORD_FIELDS[field]) if field.in?(ACTIVE_RECORD_FIELDS)
          val = ((field.in?(DECIMAL_FIELDS) && (val - val.to_i) == 0) ? val.to_i : val)
          val = ticket_type_id(val) if field == :ticket_type
          val = to_email_field(val) if field == :to_emails
        end
        val
      end

      def fetch_value(evaluate_on, field)
        return nil if evaluate_on.nil?
        return evaluate_on.safe_send(field) if evaluate_on.respond_to?(field, true) # true allows private methods
        # :nocov:
        NewRelic::Agent.notice_error(
          Workflow::Exceptions::Reader::NotFoundError.new('Field not found')
        )
        # :nocov:
        Rails.logger.error("Error while fetching the value - undefined method '#{field}' for #{evaluate_on.inspect}")
        nil
      end

      def to_email_field(val)
        result = []
        email_pattern = /<([^<>]+)>/
        val.each do |rec|
          if rec.match(/<.*?>/).present?
            result << email_pattern.match(rec)[1]
          else
            result << rec
          end
        end
        result
      end

      def display_id(evaluate_on, node)
        field_name = node[:value]
        field_type = node[:field_type].to_sym
        catalog_item_id = node[:item_id]
        field_id = node[:field_id]
        if field_type.eql?(:custom_dropdown) || field_type.eql?(:sr_custom)
          custom_drop_val = resolve_custom_field_value(evaluate_on, field_name)
          return blank_custom_value(node) if custom_drop_val.blank?
          if field_type.eql?(:sr_custom)
            if custom_drop_val.is_a?(Hash)
              node[:value] = custom_drop_val[:id]
              # Incase of multiselect custom_drop_val will be an array
            elsif custom_drop_val.is_a?(Array)
              node[:value] = custom_drop_val.map { |e| e[:id] }
            end
            return node
          end
          node[:value] = (evaluate_on.is_a?(User) ? contact_display_id(custom_drop_val, field_name) : tpcr_display_id(custom_drop_val, field_name, evaluate_on, catalog_item_id, field_id))
        else
          # handle dependent dropdown
          mod = module_name(evaluate_on)
          return blank_custom_value(node) if mod.nil?
          node = nested_dislay_id(node, evaluate_on, field_name, mod, catalog_item_id, field_id)
        end
        node
      end

      def resolve_custom_field_value(evaluate_on, field_name)
        return nil if evaluate_on.nil?
        return evaluate_on.safe_send(field_name) if evaluate_on.respond_to?(field_name, true)
        error_class = "NoMethodError"
        error_msg = "undefined method '#{field_name}' for #{evaluate_on.inspect}"
        raise Workflow::Exceptions::Reader::NotFoundError, "Field not found #{error_class} - #{error_msg}"
      rescue NameError
        error_class = "NameError"
        error_msg = "NameError"
        raise Workflow::Exceptions::Reader::NotFoundError, "Field not found #{error_class} - #{error_msg}"
      end

      def tpcr_display_id(custom_drop_val, field_name, evaluate_on, catalog_item_id, field_id)
        mod = module_name(evaluate_on)
        if mod == :catalog
          sr_display_id(custom_drop_val, catalog_item_id, field_id) if catalog_item_id.present? && field_id.present?
        else
          field = evaluate_on.workspace.safe_send("#{mod}_fields_from_cache").detect { |x| x.name == field_name }
          Rails.logger.info("#tpcr_display_id matching_field - #{field.inspect}")
          matching_value = field&.safe_send("#{mod}_picklist_value_from_cache")&.detect { |x| x[:pickable_id] == field.id && x[:value] == custom_drop_val }
          Rails.logger.info("#tpcr_display_id matching_choice - #{matching_value.inspect}")
          matching_value&.dig(:display_id)
        end
      end

      def nested_dislay_id(node, evaluate_on, field_name, mod, catalog_item_id = nil, field_id = nil)
        category_value = resolve_custom_field_value(evaluate_on, field_name)
        return blank_custom_value(node) if category_value.blank?
        if mod == :catalog
          catalog_nested_id(node, evaluate_on, category_value, mod, catalog_item_id, field_id) if catalog_item_id.present? && field_id.present?
        else
          tpcr_nested_display_id(node, evaluate_on, field_name, category_value,  mod)
        end
      end

      def tpcr_nested_display_id(node, evaluate_on, field_name, category_value, mod)
        field = evaluate_on.workspace.safe_send("#{mod}_fields_from_cache").detect { |x| x.name == field_name }
        return blank_custom_value(node) if Account.current.er_wf_sep_observability? && field.blank?
        if field.category_field?
          category_value_from_cache = Account.current.shared_picklist_value_from_cache.detect { |x| x[:value] == category_value }
        else
          category_value_from_cache = field.safe_send("#{mod}_picklist_value_from_cache").detect { |x| x[:value] == category_value }
        end
        return blank_custom_value(node) if Account.current.er_wf_sep_observability? && category_value_from_cache.blank?
        node[:value] = category_value_from_cache[:display_id]
        nested_child_display_id(node, evaluate_on, category_value_from_cache, 0, node[:nested_rules].length)
        node
      end

      def catalog_nested_id(node, evaluate_on, category_value, mod, catalog_item_id, field_id)
        field = catalog_field(catalog_item_id, field_id)
        category_value_from_cache = field.safe_send(:catalog_picklist_value_from_cache).detect { |x| x[:value] == category_value }
        node[:value] = category_value_from_cache[:id]
        nested_child_display_id(node, evaluate_on, category_value_from_cache, 0, node[:nested_rules].length, :id)
        node
      end

      def nested_child_display_id(node, evaluate_on, field_value_from_cache, level, length, key = :display_id)
        return node if level >= length
        subcategory_value = resolve_custom_field_value(evaluate_on, node[:nested_rules][level][:name])
        return blank_custom_value(node, level) if subcategory_value.blank? || field_value_from_cache.blank?
        Rails.logger.info("WORKFLOW_DEBUGGING: subcategory_value: #{subcategory_value.inspect}, field_value_from_cache[:nested_options]: #{field_value_from_cache[:nested_options].inspect}")
        value_from_cache = field_value_from_cache[:nested_options].detect { |x| x[:value] == subcategory_value }
        Rails.logger.info("WORKFLOW_DEBUGGING: value_from_cache: #{value_from_cache.inspect}")
        Rails.logger.info("WORKFLOW_DEBUGGING: node: #{node.inspect}")
        node[:nested_rules][level][:value] = value_from_cache[key] if value_from_cache.present?
        level += 1
        nested_child_display_id(node, evaluate_on, value_from_cache, level, length, key)
      end

      def blank_custom_value(node, level = nil)
        if level.present?
          node[:nested_rules][level][:value] = nil
        else
          node[:value] = nil
        end
        node
      end

      def module_name(evaluate_on)
        evaluate_on.is_a?(Catalog::RequestedItem) ? :catalog : evaluate_on&.class&.module_name
      end

      def sr_display_id(custom_drop_val, catalog_item_id, field_id)
        begin
          field = catalog_field(catalog_item_id, field_id)
          field.safe_send(:catalog_picklist_value_from_cache).detect { |x| x[:value] == custom_drop_val }[:id]
        rescue => e
          Rails.logger.error("Error while fetching the display_id - custom_drop_val: #{custom_drop_val} - catalog_item_id: #{catalog_item_id} field_id: #{field_id} Error - #{e.message}")
          Rails.logger.error("Error Backtrace - #{e.backtrace}")
          raise Workflow::Exceptions::Reader::InvalidConfiguration.new(e.message)
        end
      end

      def ticket_type_id(t_type)
        type_entry = Account.current.ticket_types_from_cache.detect { |x| x[:value] == t_type }
        type_entry.present? ? type_entry.id : nil
      end

      def lookup_field?(evaluate_on, field)
        (evaluate_on.is_a?(Helpdesk::Ticket) || evaluate_on.is_a?(Itil::Change)) &&
        (field.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_lookup']) || field.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']))
      end

      def determine_evaluate_type(evaluate_on)
        Rails.logger.info "[EVALUATOR] determining evaluate_type for evaluate_on: #{evaluate_on}"
        case evaluate_on.class.name.to_s
        when 'Itil::Change'
          :change
        when 'Itil::Release'
          :release
        when 'Itil::Problem'
          :problem
        when 'Helpdesk::Ticket'
          :ticket
        else
          nil
        end
      end
    end
  end
end
