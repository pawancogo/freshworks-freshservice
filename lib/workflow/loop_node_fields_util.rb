# frozen_string_literal: true
module Workflow
  module LoopNodeFieldsUtil
    include Va::Constants
    include Va::WfAutomationDefinition
    include LookupDataHelperMethods
    include ::Itil::Evaluators::FsObjectUtil

    OTHER_DEFAULT_FIELDS = [:group_id, 'category', :department_name, :responder_id, :department_id, :owner_id].freeze
    SPECIAL_KEYS = { agent: [:responder_id, :owner_id], group: :group_id, category: 'category', department: [:department_name, :department_id], change_window: :wf_maintenance_window}.freeze
    NOT_SUPPORTED_PLACEHOLDER_FIELDS = %w(change_window url).freeze
    NOT_SUPPORTED_CONDITION_FIELDS = %w(requester planned_effort).freeze

    private

    def get_current_scoper
      Workspace.current.presence || Account.current
    end

    def task_parent_entity
      :ticket
    end

    def dropdown_field?(field = nil)
      field_to_check = field || @loop_field_context
      %w[custom_dropdown custom_multi_select_dropdown].include?(field_to_check.field_type)
    end

    def name_field?(field = nil)
      field_to_check = field || @loop_field_context
      %w[agent requester group].include?(field_to_check.name)
    end

    def nested_field?(field = nil)
      field_to_check = field || @loop_field_context
      %w[default_category nested_field].include?(field_to_check.field_type)
    end

    def default_category_field?(field = nil)
      field_to_check = field || @loop_field_context
      field_to_check.field_type == 'default_category'
    end

    def all_lookup_field?(field = nil)
      field_to_check = field || @loop_field_context
      %w[custom_lookup custom_multi_lookup].include?(field_to_check.field_type)
    end

    def multi_lookup_or_multi_dropdown?(field = nil)
      field_to_check = field || @loop_field_context
      %w[custom_multi_select_dropdown custom_multi_lookup].include?(field_to_check.field_type)
    end

    def multi_select_field?(field = nil)
      field_to_check = field || @loop_field_context
      %w[custom_multi_select_dropdown].include?(field_to_check.field_type)
    end

    def custom_date?(field = nil)
      field_to_check = field || @loop_field_context
      field_to_check.field_type == 'custom_date'
    end

    def default_date_field?(field = nil)
      field_to_check = field || @loop_field_context
      %w[planned_end_date planned_start_date].include?(field_to_check.name) if field_to_check.present?
    end

    def user_lookup_field?(field = nil)
      field_to_check = field || @loop_field_context
      LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(field_to_check.data_source)
    end

    def ticket_fields_data(parent_module = nil)
      collect_fields_data(get_current_scoper, 'ticket', parent_module)
    end

    def change_fields_data(parent_module = nil)
      collect_fields_data(get_current_scoper, 'change', parent_module)
    end

    def task_fields_data(parent_module = nil)
      collect_fields_data(get_current_scoper, 'task', parent_module)
    end

    def problem_fields_data(parent_module = nil)
      collect_fields_data(get_current_scoper, 'problem', parent_module)
    end

    def tcpr_placeholder_and_condition_fields(name, parent_module = nil)
      @mod = name.to_sym
      safe_send("#{@mod}_fields_data", parent_module)
    end

    def get_asset_fields(_module_type)
      filter_list = common_filters.blank? ? [] : common_filters.map { |item| item.merge({field_type: 'associated_asset_ids'}) }
      filter_list.concat(asset_placeholder_fields)
    end

    def default_category_flag_enabled?
      default_category_field? && !Account.current.features_included?(:default_category)
    end

    # Common method to collect fields data from any module type
    # @param scoper [Account, Workspace] The account or workspace to collect fields from
    # @param module_name [String] The name of the module (ticket, change, release, problem)
    # @param custom_labels_method [Symbol, nil] Optional method to fetch custom labels
    # @return [Array] List of field data
    def collect_fields_data(scoper, module_type, parent_module = nil)
      filter_list = []
      field_hash = []
      data = {}

      instance_variable_set(:@overriden_module_type, module_type.to_sym)
      safe_send("#{module_type}_filters_def", data)

      fields = (module_type == 'task') ? scoper.send("#{module_type}_fields_from_cache", parent_module) : scoper.send("#{module_type}_fields_from_cache")

      data[module_type.to_sym].each do |item|
        mapped_key = SPECIAL_KEYS.find { |_k, v| Array(v).include?(item[:name]) }&.first
        field = fields.detect { |field| field.name.to_sym == item[:name] || field.name.to_sym == mapped_key }
        item[:field_type] = field.field_type if field.present?
        next unless (field&.respond_to?(:is_default_field?) ? field.is_default_field? : field&.default) || OTHER_DEFAULT_FIELDS.include?(item[:name])
        field_hash << item
      end
      filter_list.concat(field_hash)

      fields.each do |item|
        @loop_field_context = item
        next if item.deleted || default_category_flag_enabled?
        filter_list.concat(get_placeholder_values) unless NOT_SUPPORTED_PLACEHOLDER_FIELDS.include?(item.name)
        next if NOT_SUPPORTED_CONDITION_FIELDS.include?(item.name)

        special_keys = Array(SPECIAL_KEYS[item.name.to_sym])
        search_keys = [item.name.to_sym, *special_keys].compact
        field = field_hash.find do |fl|
          # :nocov:
          search_keys.include?(fl[:field_name]&.to_sym) || search_keys.include?(fl[:name]&.to_sym)
          # :nocov:
        end
        build_condition_hash(filter_list, item, module_type.to_sym) if field.nil?
      end
      filter_list.prepend(other_task_placeholders).flatten! if module_type.to_sym.eql?(:task)
      filter_list
    ensure
      remove_instance_variable(:@overriden_module_type) if instance_variable_defined?(:@overriden_module_type)
    end

    def other_task_placeholders
      other_placeholder = {
        'ID' => 'id',
        'Start Date' => 'start_date',
        'Stack Rank' => 'stack_rank'
      }

      res = []
      other_placeholder.each do |placeholder_value, placeholder_name|
        res << {
          placeholder_name: placeholder_name,
          placeholder_value: placeholder_value,
          visible: false,
          operator_type: 'loop_block'
        }
      end
      res
    end

    def get_multiselect_fields(module_type, name)
      @is_multiselect_field = true
      @mod = module_type

      fields = safe_send("#{module_type}_loop_block_custom_fields")
      return [] if fields.blank?

      @loop_field_context = fields.find { |field| field.name == name }
      return [] if @loop_field_context.blank?

      filter_list = []
      build_condition_custom_filters(filter_list, @loop_field_context, module_type.to_sym)

      filter_list << add_placeholder(@loop_field_context, :lookup) if all_lookup_field?
      filter_list << add_placeholder(@loop_field_context, :user_lookup) if user_lookup_field?
      filter_list << add_placeholder(@loop_field_context, :default)
      @is_multiselect_field = false
      filter_list
    end

    def get_sr_fields(module_type, field_id, item_id)
      @mod = module_type
      @is_multiselect_field = true
      item = get_current_scoper.catalog_items.find_by(id: item_id)
      return [] if item.blank?

      @loop_field_context = item.custom_fields.find { |field| field.id == field_id }
      return [] if @loop_field_context.blank?

      filter_list = []
      field = all_lookup_field? ? build_lookup_filter_hash(@loop_field_context, true) : build_itil_filter_hash(@loop_field_context, [any, none], true)
      field[:field_name] = field[:name]
      field[:name] = multi_select_field? ? 'display_id' : 'id'
      field.delete(:getter) # removing the getter to avoid conflict with the loop source and lookup fields

      filter_list << add_placeholder(@loop_field_context, :lookup) if all_lookup_field?
      filter_list << add_placeholder(@loop_field_context, :user_lookup) if user_lookup_field?
      filter_list << add_placeholder(@loop_field_context, :default)
      filter_list << field
      @is_multiselect_field = false
      filter_list.compact
    end

    def get_placeholder_values
      filter_list = []
      if MULTI_SELECT_MODULES.include?(@mod) && (multi_lookup_or_multi_dropdown? || all_lookup_field?)
        filter_list << add_placeholder(@loop_field_context, :lookup) if all_lookup_field?
        filter_list << add_placeholder(@loop_field_context, :user_lookup) if user_lookup_field?
      elsif custom_date?(@loop_field_context) || default_date_field?
        filter_list << add_placeholder(@loop_field_context, :date)
      end

      filter_list << add_placeholder(@loop_field_context, :default)
      filter_list
    end

    def asset_placeholder_fields
      [
        { placeholder_name: 'id', placeholder_value: I18n.t('js_translations.workflow_lookup.loop_placeholder.asset_id_label'), operator_type: 'loop_block' },
        { placeholder_name: 'name', placeholder_value: I18n.t('js_translations.workflow_lookup.loop_placeholder.asset_name_label'), operator_type: 'loop_block' }
      ]
    end

    def get_parser_data
      [
        {
          name: 'data',
          value: I18n.t('js_translations.workflow_lookup.loop_placeholder.data_label'),
          placeholder_name: 'data',
          placeholder_value: I18n.t('js_translations.workflow_lookup.loop_placeholder.data_label'),
          domtype: 'text',
          operatortype: 'text',
          effective_domtype: "custom_text",
          operator_type: 'loop_block'
        }
      ]
    end

    def create_nested_field_placeholder(field)
      name = placeholder_name(field)
      {
        name: get_placeholder_name(name, field),
        value: field.label
      }
    end

    def placeholder_name(field)
      return field.name if field.is_a?(Itil::ItTaskFormField)
      if field.respond_to?(:is_default_field?) && field.is_default_field?
        field.name
      else
        field.name[0...field.name.rindex('_')]
      end
    end

    def build_condition_custom_filters(filter_hash, field, module_type)
      special_case = [none]
      nested_special_case = [any, none]
      if MULTI_SELECT_MODULES.include?(module_type) && multi_select_field?
        dom_type = field.dom_type
        choices = choices(field, module_type)
      elsif all_lookup_field?
        choices = []
      else
        dom_type = (module_type == :ticket) ? ticket_fields_domtype(field) : itil_fields_domtype(field)
        choices = (module_type == :ticket) ? ticket_choices(field, special_case, nested_special_case) : itil_choices(field, special_case, nested_special_case)
      end
      cond_data = {
        name: field.name, value: RailsFullSanitizer.sanitize(field.translated_label), field_type: field.field_type,
        domtype: dom_type, choices: choices, action: :set_custom_field, nested_fields: nested_fields(field),
        operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(field.field_type, "text".freeze)
      }
      cond_data[:state] = field.state if module_type.eql?(:ticket)
      cond_data[:effective_domtype] = effective_domtype(field)
      if MULTI_SELECT_MODULES.include?(module_type) && multi_lookup_or_multi_dropdown?
        cond_data[:getter] = 'multi_select_fields' unless @is_multiselect_field
        cond_data[:name] = field.prefered_ff_col
        cond_data[:field_name] = field.name
      end
      cond_data.merge!({domtype: 'autocomplete_multiple_select', data_url: LookupFields::Constants::LOOKUP_LINK, data_search_name: field.name, data_source: LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source] }) if (module_type.eql?(:ticket) || module_type.eql?(:change)) && all_lookup_field?
      cond_data.merge!({name: field.prefered_ff_col, getter: 'lookup_fields'}) if (module_type.eql?(:ticket) || module_type.eql?(:change)) && field.lookup_field?
      if @is_multiselect_field
        if field.multi_lookup_field?
          cond_data[:name] = 'id'
        elsif field.multi_select_field?
          cond_data[:name] = 'display_id'
        end
      end
      filter_hash.push(cond_data)
    end

    def choices(field, module_type)
      module_type.eql?(:ticket) ? field.level1_choices.collect { |c| [c.display_id, c.translated_value] } : field.picklist_values.collect { |c| [c.display_id, c.translated_value] }
    end

    def construct_nested_fields
      fields_method = (@mod == :ticket) ? :nested_ticket_fields : :nested_fields

      # Build a hash of nested fields by level
      @loop_field_context.send(fields_method).each_with_object({}) do |field, nested_fields|
        case field[:level]
        when 2
          nested_fields[:subcategory] = create_nested_field_placeholder(field)
        when 3
          nested_fields[:items] = create_nested_field_placeholder(field)
        else
          []
        end
      end
    end

    def default_fields_label
      @mod.eql?(:ticket) ? Helpdesk::TicketField.customised_labels_for_default_fields : Itil::ChangeField.change_fields_custom_labels
    end

    def add_placeholder(item, type)
      name = placeholder_name(item)
      placeholder = {
        placeholder_name:  get_placeholder_name(name, item, type),
        placeholder_value: get_placeholder_value(type, item),
        visible: false,
        operator_type:     'loop_block',
      }
      placeholder[:nested_fields] = construct_nested_fields if nested_field?

      placeholder
    end

    def get_placeholder_name(name, field, type = :default)
      case type
      when :date        then "#{name}_iso"
      when :lookup      then @is_multiselect_field ? "value" : name.to_s
      when :user_lookup then @is_multiselect_field ? "email" : "#{name}_email"
      else                   default_placeholder_name(field, name)
      end
    end

    def get_placeholder_value(type, item)
      case type
      when :date
        I18n.t("js_translations.workflow_lookup.loop_placeholder.iso_label", label: item.label)
      when :lookup
        item.label
      when :user_lookup
        I18n.t("js_translations.workflow_lookup.reader_placeholder.email_label", label: item.label)
      else
        default_placeholder_value(item)
      end
    end

    def default_placeholder_name(field, name)
      return task_default_placeholder_name[field.name] if field.is_a?(Itil::ItTaskFormField) && %w[group_id owner_id].include?(field.name)

      return "value"     if dropdown_field? && @is_multiselect_field
      return "id"        if @is_multiselect_field
      return "#{name}.name" if name_field?
      return "#{name}_id"   if all_lookup_field?
      return "#{name}_def"  if default_category_field?
      name.to_s
    end

    def task_default_placeholder_name
      {
        'group_id' => 'group.name',
        'owner_id' => 'agent.name'
      }
    end

    def default_placeholder_value(item)
      if item.respond_to?(:is_default_field?) && item.is_default_field?
        (default_fields_label&.fetch(item.name.to_sym, nil) || item.label)
      elsif all_lookup_field?
        I18n.t("js_translations.workflow_lookup.reader_placeholder.id_label", label: item.label)
      else
        item.label
      end
    end

    def build_condition_hash(filter_list, item, module_type)
      case module_type
      when :task
        build_task_condition_custom_filters(filter_list, item)
      else
        build_condition_custom_filters(filter_list, item, module_type)
      end
    end

    def build_task_condition_custom_filters(filter_list, item)
      special_case = [none]
      field_label = item.translated_label
      dom_type = item.dom_type
      choices = task_choices(item, special_case)
      cond_data = {
        name: item.name, value: RailsFullSanitizer.sanitize(field_label), field_type: item.field_type,
        domtype: dom_type, choices: choices, action: :set_custom_field,
        operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(item.field_type.to_s, 'text')
      }
      cond_data[:effective_domtype] = item.date_only? ? 'date' : 'date_time' if dom_type == 'date'
      filter_list.push(cond_data)
    end

    def task_choices(field, special_cases)
      special_cases + field.choices.collect { |c| [c.id, c.translated_value] }
    end
  end
end
