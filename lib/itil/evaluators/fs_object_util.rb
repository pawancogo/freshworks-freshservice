# frozen_string_literal: true

module Itil
  module Evaluators
    module FsObjectUtil
      include Va::WfAutomationDefinition
      include Itil::BusinessObject::BoConstants
      include Itil::BusinessObject::Fields

      # Builds unique field configuration to reduce duplication
      # @param name [Symbol] The field name
      # @param label_method [Symbol] The method to get the label
      # @param choices_method [Symbol] The method to get the choices
      # @return [Hash] Unique field configuration
      def self.build_unique_field_config(name, label_method, choices_method)
        {
          name: name,
          value: label_method,
          domtype: :dropdown,
          choices: choices_method,
          operatortype: :multi_select_choicelist,
          visible: true
        }
      end

      # Configuration for different ITIL modules (ticket, problem, release, change)
      # Each module defines its cache method, status/priority choices, and unique fields
      MODULE_FIELD_CONFIG = {
        ticket: {
          status_choices: :ticket_statuses,
          priority_choices: :ticket_priorities,
          status_label: :ticket_status_label,
          priority_label: :ticket_priority_label,
          unique_fields: {
            'default_source' => build_unique_field_config(:source, :ticket_source_label, :ticket_sources),
            'default_ticket_type' => build_unique_field_config(:ticket_type, :ticket_type_label, :ticket_types),
            'default_urgency' => build_unique_field_config(:urgency, :ticket_urgency_label, :ticket_urgencies),
            'default_impact' => build_unique_field_config(:impact, :ticket_impact_label, :ticket_impacts)
          }
        },
        problem: {
          status_choices: :itil_module_statuses,
          priority_choices: :problem_priority_choices,
          status_label: :problem_status_label,
          priority_label: :problem_priority_label,
          unique_fields: {
            'default_impact' => build_unique_field_config(:impact, :problem_impact_label, :problem_impact_choices)
          }
        },
        release: {
          status_choices: :itil_module_statuses,
          priority_choices: :release_priority_choices,
          status_label: :release_status_label,
          priority_label: :release_priority_label,
          unique_fields: {
            'default_release_type' => build_unique_field_config(:release_type, :release_type_label, :release_type_choices)
          }
        },
        change: {
          status_choices: :itil_module_statuses,
          priority_choices: :change_priority_choices,
          status_label: :change_status_label,
          priority_label: :change_priority_label,
          unique_fields: {
            'default_change_type' => build_unique_field_config(:change_type, :change_type_label, :change_type_choices),
            'default_impact' => build_unique_field_config(:impact, :change_impact_label, :change_impact_choices),
            'default_risk' => build_unique_field_config(:risk, :change_risk_label, :change_risk_choices)
          }
        },
        task: {
          status_choices: :itil_task_statuses,
          unique_fields: {}
        }
      }.freeze

      # Cached field configurations for better performance
      @field_config_cache = {}

      # Initialize field config cache for each instance
      def initialize_field_config_cache
        @field_config_cache ||= {}
      end

      # Returns field configuration for custom object identity fields
      # @param bo_id [String] Business object ID for custom object fields
      # @return [Array] Array of processed field objects with UI metadata
      def co_identity_field(bo_id, lego_entity, input, id_only_search = false)
        id_only_search ? process_fields(list_co_identity_fields(bo_id, lego_entity, input, true)) : list_co_identity_fields(bo_id, lego_entity, input)
      end

      # Returns field configuration for ticket objects
      # @param field [Object] The field object containing field_type and other properties
      # @return [Array] Array of field configuration objects
      def list_ticket_fields(field, input)
        list_module_fields(field, input, :ticket)
      end

      # Returns field configuration for problem objects
      # @param field [Object] The field object containing field_type and other properties
      # @return [Array] Array of field configuration objects
      def list_problem_fields(field, input)
        list_module_fields(field, input, :problem)
      end

      # Returns field configuration for release objects
      # @param field [Object] The field object containing field_type and other properties
      # @return [Array] Array of field configuration objects
      def list_release_fields(field, input)
        list_module_fields(field, input, :release)
      end

      # Returns field configuration for change objects
      # @param field [Object] The field object containing field_type and other properties
      # @return [Array] Array of field configuration objects
      def list_change_fields(field, input)
        list_module_fields(field, input, :change)
      end

      # Returns field configuration for user objects
      # @param object_type [Symbol] The type of user object (:requester or :agent)
      # @return [Array] Array of processed field objects with UI metadata
      def user_fields(object_type, input, id_only_search = false)
        id_only_search ? process_fields(list_user_fields(object_type, input, id_only_search)) : list_user_fields(object_type, input, id_only_search)
      end

      # Returns field configuration for group objects
      # @return [Array] Array of processed field objects with UI metadata
      def group_fields(input, id_only_search = false)
        id_only_search ? process_fields(list_group_fields(input, id_only_search)) : list_group_fields(input, id_only_search)
      end

      # Returns field configuration for location objects
      # @return [Array] Array of processed field objects with UI metadata
      def location_fields(input, id_only_search = false)
        id_only_search ? process_fields(list_location_fields(input, id_only_search)) : list_location_fields(input, id_only_search)
      end

      # Returns field configuration for CAB (Change Advisory Board) objects
      # @return [Array] Array of processed field objects with UI metadata
      def cab_fields(input, id_only_search = false)
        id_only_search ? process_fields(list_cab_fields(input, id_only_search)) : list_cab_fields(input, id_only_search)
      end

      # Returns field configuration for department objects
      # @return [Array] Array of processed field objects with UI metadata
      def department_fields(input, id_only_search = false)
        id_only_search ? process_fields(list_department_fields(input, id_only_search)) : list_department_fields(input, id_only_search)
      end

      # Returns field configuration for service item objects
      # @param scoper [Object] The scoper object containing catalog items
      # @return [Array] Array of processed field objects with UI metadata
      def service_item_fields(input, scoper, id_only_search = false)
        id_only_search ? process_fields(list_service_item_fields(input, scoper, id_only_search)) : list_service_item_fields(input, scoper, id_only_search)
      end

      # Returns field configuration for config item objects
      # @return [Array] Array of processed field objects with UI metadata
      def config_item_fields(input, id_only_search = false)
        id_only_search ? process_fields(list_config_item_fields(input, id_only_search)) : list_config_item_fields(input, id_only_search)
      end

      # Returns field configuration for task objects
      # @param field [Object] The field object containing field_type and other properties
      # @param module_type [Symbol] The module type for the task
      # @return [Array] Array of field configuration objects
      def list_task_fields(field, input)
        return [] if field.nil?
        field_type = field.field_type.to_s
        module_config = MODULE_FIELD_CONFIG[:task]
        return [] unless module_config
        result = process_field_type(field_type, field, module_config, :task, input)
        result.empty? ? [] : [process_field_placeholders(result, input), [process_id_placeholder(result, input, field.field_type)]]
      end

      # Unified method to list fields for any ITIL module (ticket, problem, release, change)
      # Handles both common fields (status, priority, group, department, category) and
      # module-specific unique fields
      # @param field [Object] The field object containing field_type and other properties
      # @param module_type [Symbol] The module type (:ticket, :problem, :release, :change)
      # @return [Array] Array of field configuration objects or empty array if no configuration found
      def list_module_fields(field, input, module_type)
        module_config = MODULE_FIELD_CONFIG[module_type.to_sym]
        return [] unless module_config
        field_type = field.field_type.to_s
        result = process_field_type(field_type, field, module_config, module_type, input)
        result.empty? ? [] : [process_field_placeholders(result, input), [process_id_placeholder(result, input, field_type, module_type)]]
      end

      private

      def process_field_placeholders(result, input)
        return [] if result.blank?
        placeholder_list = []
        if result.dig(:domtype) == :nested_field
          placeholder_list << { placeholder_name: "value", placeholder_value: input[:label] }
        else
          placeholder_list << { placeholder_name: "", placeholder_value: input[:label] }
        end
        placeholder_list
      end

      def process_id_placeholder(result, input, field_type = nil, module_type = nil)
        id_result = result.dup
        id_result[:name] = Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_type.to_s) ? "#{input[:key]}.#{id_result[:name]}" : input[:key]
        id_result[:value] = input[:label]
        id_result[:source] ||= module_type&.to_s
        id_result
      end

      def process_field_type(field_type, field, module_config, module_type = nil, input = nil)
        # Handle unique fields specific to this module
        return process_unique_field(module_config[:unique_fields][field_type]) if module_config[:unique_fields]&.key?(field_type)
        # Handle common fields
        process_common_field(field_type, field, module_config, module_type, input)
      end

      def process_unique_field(unique_field)
        result = case unique_field
                when Proc
                  unique_field.call
                when Symbol
                  send(unique_field)
                else
                  resolve_field_config(unique_field)
        end
        (result.presence || {})
      end

      def process_common_field(field_type, field, module_config, module_type = nil, input = nil)
        case field_type
        when 'default_status'
          build_dropdown_field(:status, module_config[:status_label], module_config[:status_choices])
        when 'default_priority'
          build_dropdown_field(:priority, module_config[:priority_label], module_config[:priority_choices])
        when 'default_group'
          build_group_field
        when 'default_department'
          build_department_field
        when 'default_category', 'nested_field'
          build_nested_field(field, input, field_type)
        when 'custom_dropdown'
          build_custom_field(field, module_type, input)
        else
          {}
        end
      end

      # Unified field processing method to eliminate code duplication
      # Processes a list of fields and applies common transformations for UI rendering
      # @param field_list [Array] Array of field objects to process
      # @return [Array] Array of processed field objects with UI metadata
      def process_fields(field_list)
        return [] if field_list.blank?
        field_list.each_with_object([]) do |field, fields_list|
          @reader_field_context = field.with_indifferent_access
          next if @reader_field_context['deleted']
          fields_list.push(reader_field_for_lookup_value_placeholder('reader')) if reader_lookup_field?
          fields_list.push(reader_field_for_user_email_placeholder('reader')) if reader_user_lookup_field?
          fields_list.push(reader_field_with_ui_metadata('reader'))
        end
      end

      # Unified caching helper to eliminate duplication
      def cached_field_list(cache_key, &block)
        initialize_field_config_cache
        @field_config_cache[cache_key] ||= yield
      end

      # Optimized field list methods with unified caching
      def list_group_fields(input, id_only_search = false)
        cached_field_list("group_fields_#{input[:key]}_#{input[:label]}_#{id_only_search}") { build_group_field_list(input, id_only_search) }
      end

      def list_location_fields(input, id_only_search = false)
        cached_field_list("location_fields_#{input[:key]}_#{input[:label]}_#{id_only_search}") { build_location_field_list(input, id_only_search) }
      end

      def list_department_fields(input, id_only_search = false)
        cached_field_list("department_fields_#{input[:key]}_#{input[:label]}_#{id_only_search}") { build_department_field_list(input, id_only_search) }
      end

      def list_cab_fields(input, id_only_search = false)
        cached_field_list("cab_fields_#{input[:key]}_#{input[:label]}_#{id_only_search}") { build_cab_field_list(input, id_only_search) }
      end

      # Optimized user field methods
      def list_user_fields(object_type, input, id_only_search = false)
        cached_field_list("user_fields_#{object_type}_#{input[:key]}_#{input[:label]}_#{id_only_search}") { build_user_field_list(object_type, input, id_only_search) }
      end

      # Unified field list builder to eliminate duplication
      def build_standard_field_list(input, entity_type, id_only_search)
        if id_only_search
          [build_auto_complete_field(:id, input[:key], "#{input[:label]}", entity_type, :detailed)]
        else
          [
            { placeholder_name: :id, placeholder_value: "#{input[:label]} #{I18n.t('id')}" },
            { placeholder_name: :name, placeholder_value: input[:label] }
          ]
        end
      end

      # Specific field list builders using the unified method
      def build_group_field_list(input, id_only_search)
        build_standard_field_list(input, :group, id_only_search)
      end

      def build_location_field_list(input, id_only_search)
        build_standard_field_list(input, :location, id_only_search)
      end

      def build_department_field_list(input, id_only_search)
        build_standard_field_list(input, :department, id_only_search)
      end

      def build_cab_field_list(input, id_only_search)
        build_standard_field_list(input, :cab, id_only_search)
      end

      def build_user_field_list(object_type, input, id_only_search)
        case object_type.to_sym
        when :requesters, :all_users
          build_requester_field_list(input, id_only_search)
        when :agents
          build_agent_field_list(input, id_only_search)
        else
          []
        end
      end

      # Unified user field list builder
      def build_user_field_list_template(input, id_field, entity_type, id_only_search)
        if id_only_search
          [build_auto_complete_field(id_field, input[:key], "#{input[:label]}", entity_type, :detailed)]
        else
          [
            { placeholder_name: :name, placeholder_value: "#{input[:label]} #{I18n.t('user.name')}" },
            { placeholder_name: id_field, placeholder_value: "#{input[:label]} #{I18n.t('id')}" },
            { placeholder_name: :email, placeholder_value: "#{input[:label]} #{I18n.t('user.email')}" }
          ]
        end
      end

      def build_requester_field_list(input, id_only_search)
        build_user_field_list_template(input, :id, :requester, id_only_search)
      end

      def build_agent_field_list(input, id_only_search)
        build_user_field_list_template(input, :id, :agent, id_only_search)
      end

      def list_service_item_fields(input, scoper, id_only_search = false)
        cached_field_list("service_item_fields_#{input[:key]}_#{input[:label]}_#{id_only_search}") { build_service_item_field_list(input, scoper, id_only_search) }
      end

      def list_config_item_fields(input, id_only_search = false)
        cached_field_list("config_item_fields_#{input[:key]}_#{input[:label]}_#{id_only_search}") { build_config_item_field_list(input, id_only_search) }
      end

      def list_co_identity_fields(bo_id, lego_entity, input, id_only_search = false)
        cached_field_list("co_identity_fields_#{bo_id}_#{input[:key]}_#{input[:label]}_#{id_only_search}") { build_co_identity_field_list(bo_id, lego_entity, input, id_only_search) }
      end

      def build_service_item_field_list(input, scoper, id_only_search)
        build_standard_field_list(input, :service_item, id_only_search)
      end

      def build_config_item_field_list(input, id_only_search)
        build_standard_field_list(input, :asset, id_only_search)
      end

      def build_co_identity_field_list(bo_id, lego_entity, input, id_only_search)
        return [build_auto_complete_field(:bo_display_id, input[:key], "#{input[:label]}", :custom_object, :custom_object, bo_id)] if id_only_search
        lego_entity_hash_with_choices = choices_for_entity(lego_entity)
        fields_list = []
        lego_entity_hash_with_choices["fields"].pluck("name", "label").each_with_object([]) do |field|
          fields_list << { placeholder_name: field[0], placeholder_value: "#{input[:label]} #{I18n.t('id')}" } if field[0].eql?("bo_display_id")
          fields_list << { placeholder_name: field[0], placeholder_value: "#{input[:label]}" } if field[0].eql?(lego_entity.form_options['fs_identity_fields'].to_s)
        end
        return fields_list
      end

      # Resolves field configuration by processing nested values
      # @param config [Hash, Proc, Symbol, String] The configuration to resolve
      # @return [Hash] Resolved configuration hash
      def resolve_field_config(config)
        return config unless config.is_a?(Hash)
        config.transform_values do |value|
          case value
          when Proc
            value.call
          when Symbol
            send(value) rescue value
          when Hash
            resolve_field_config(value)
          else
            value
          end
        end
      end

      # Builds dropdown field configuration with consistent structure
      # @param field_name [Symbol] The name of the field
      # @param label_source [Proc, Symbol, String] The source for the field label
      # @param choices_source [Proc, Symbol, Array] The source for the field choices
      # @return [Hash] Dropdown field configuration hash
      def build_dropdown_field(field_name, label_source, choices_source)
        {
          name: field_name,
          value: resolve_value(label_source),
          choices: resolve_value(choices_source),
          visible: true
        }.merge(COMMON_FIELD_CONFIGS[:status])
      end

      # Builds group field configuration
      # @return [Hash] Group field configuration hash
      def build_group_field
        {
          name: :group_id,
          value: CustomTranslate.by_strategy('module_names.Groups'),
          choices: [any_group, none].concat(groups),
          visible: true
        }.merge(COMMON_FIELD_CONFIGS[:status])
      end

      def build_requester_groups
        {
          id: :wf_requester_groups,
          name: :wf_requester_groups,
          value: I18n.t('module_names.Groups'),
          label: I18n.t('module_names.Groups'),
          type: :multiple_select,
          domtype: :multiple_select,
          choices: [any_group, none].concat(groups),
          operatortype: :multi_select_choicelist
        }
      end

      # Builds department field configuration
      # @return [Hash] Department field configuration hash
      def build_department_field
        {
          name: :department_id,
          value: msp_content_change('department_name'),
          visible: true
        }.merge(COMMON_FIELD_CONFIGS[:auto_complete]).merge(dep_hash)
      end

      # Builds category field configuration for the specified cache method
      # @return [Hash] Category field configuration hash or empty hash if field not found
      def build_nested_field(field, input = nil, field_type = nil)
        special_case = [any, none]
        {
          name: field.field_name,
          value: I18n.t('catalog.item.category'),
          field_type: (field_type == 'default_category') ? 'category_dep_dd' : 'dependent_dd',
          domtype: :nested_field,
          choices: field.nested_choices_with_special_case(special_case, true),
          action: :set_custom_field,
          operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(field.field_type, 'text'),
          nested_fields: nested_fields(field, input),
          visible: true
        }
      end

      # Builds custom field configuration for dropdown and nested fields
      # @param field [Object] The field object containing field properties
      # @return [Hash] Custom field configuration hash
      def build_custom_field(field, module_type = nil, input = nil)
        {
          name: field.name,
          value: RailsFullSanitizer.sanitize(field.translated_label),
          field_type: field.field_type,
          domtype: field.dom_type,
          choices: subflow_msf_choices(field, module_type),
          action: :set_custom_field,
          nested_fields: nested_fields(field, input),
          operatortype: Va::Constants::CF_WF_OPERATOR_TYPES.fetch(field.field_type.to_s, 'text'.freeze),
          visible: true
        }
      end

      # Choices for custom dropdown in subflow
      # @param field [Object] The field object containing field properties
      # @return [Array] Custom dropdown choices hash
      def subflow_msf_choices(field, module_type)
        case module_type.to_sym
        when :ticket
          field.level1_choices.collect { |c| [c.value, c.translated_value] }
        when :task
          field.choices.collect { |c| [c.id.to_i, c.translated_value] }
        else
          field.picklist_values.collect { |c| [c.value, c.translated_value] }
        end
      end

      # Builds text field configuration
      # @param column_name [Symbol] The column name for the field
      # @param label [String] The display label for the field
      # @return [Hash] Text field configuration hash
      def build_text_field(column_name, label)
        {
          id: column_name.to_s,
          name: column_name.to_s,
          value: label
        }.merge(COMMON_FIELD_CONFIGS[:text])
      end

      # Builds user ID field configuration
      # @param user_type [Symbol] The type of user (:requester or :agent)
      # @return [Hash] User ID field configuration hash
      def build_user_id_field(user_type, label, source_type)
        {
          id: user_type,
          name: user_type,
          value: label,
          label: label,
          source_type: source_type
        }.merge(COMMON_FIELD_CONFIGS[:auto_complete])
      end

      def build_email_field(column_name, label, source_type)
        {
          id: column_name,
          name: column_name,
          value: label,
          label: label,
          column_name: column_name,
          data_url: (source_type == :requesters) ? search_autocomplete_requesters_path : all_users_search_autocomplete_index_path,
          operatortype: :email,
          field_options: {
            source_id: LOOKUP_ID_BY_NAME[:requester].to_s,
            field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s
          }
        }
      end

      def build_reporting_manager_id_field(column_name, label, source_type)
        {
          id: column_name,
          name: column_name,
          value: label,
          type: FIELD_TYPES[:number],
          label: label,
          domtype: :dropdown,
          operatortype: :multi_select_choicelist,
          choices: [[''.freeze, I18n.t('none')], [-1, I18n.t('admin.workflow.type_to_search_users')]],
          data_url: (source_type == :requester) ? search_autocomplete_requesters_path : all_users_search_autocomplete_index_path,
          field_options: {
            source_id: LOOKUP_ID_BY_NAME[source_type].to_s,
            field_type: FIELD_OPTIONS_FIELD_TYPE[:auto_complete].to_s
          }
        }
      end

      # Builds service item ID field configuration
      # @return [Hash] Service item ID field configuration hash
      def build_service_item_id_field
        {
          id: 'service_item_id',
          name: 'service_item_id',
          value: I18n.t('id'),
          source_type: :service_item
        }.merge(COMMON_FIELD_CONFIGS[:auto_complete])
      end

      # Builds stage field configuration
      # @param stage_choices [Hash] Hash of stage choices
      # @return [Hash] Stage field configuration hash
      def build_stage_field(stage_choices)
        {
          id: 'stage',
          name: 'stage',
          value: I18n.t('catalog.item.stage'),
          choices: stage_choices
        }.merge(COMMON_FIELD_CONFIGS[:status])
      end

      # Builds custom fields field configuration
      # @return [Hash] Custom fields field configuration hash
      def build_custom_fields_field
        {
          id: 'custom_fields',
          name: 'custom_fields',
          value: I18n.t('admin.workflow.asset_type_fields'),
          domtype: :custom_fields,
          operatortype: :custom_fields
        }
      end

      # Resolves value from various sources (Proc, Symbol, String, etc.)
      # @param value [Proc, Symbol, String, Object] The value to resolve
      # @return [Object] Resolved value
      def resolve_value(value)
        case value
        when Proc
          value.call
        when Symbol
          send(value) rescue value
        else
          value
        end
      end

      # Unified memoization helper for module configuration methods
      def memoized_config_value(instance_var, &block)
        instance_variable_get(instance_var) || instance_variable_set(instance_var, yield)
      end

      # Ticket module configuration methods with unified memoization
      def ticket_status_label
        memoized_config_value(:@ticket_status_label) { ticket_fields_custom_label[:status] }
      end

      def ticket_priority_label
        memoized_config_value(:@ticket_priority_label) { ticket_fields_custom_label[:priority] }
      end

      def ticket_type_label
        memoized_config_value(:@ticket_type_label) { I18n.t('ticket_fields.form_fields.ticket_type') }
      end

      def ticket_source_label
        memoized_config_value(:@ticket_source_label) { ticket_fields_custom_label[:source] }
      end

      def ticket_urgency_label
        memoized_config_value(:@ticket_urgency_label) { ticket_fields_custom_label[:urgency] }
      end

      def ticket_impact_label
        memoized_config_value(:@ticket_impact_label) { ticket_fields_custom_label[:impact] }
      end

      def ticket_type_config
        memoized_config_value(:@ticket_type_config) do
          "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::TicketConfiguration".constantize.fetch('ticket_action_for', :ticket_type, options: { ticket_types_for_action: ticket_types_for_action })
        end
      end

      # Problem module configuration methods with unified memoization
      def problem_priority_choices
        memoized_config_value(:@problem_priority_choices) { Itil::ProblemConstants.priorities_list_name }
      end

      def problem_status_label
        memoized_config_value(:@problem_status_label) { I18n.t('ticket.status') }
      end

      def problem_priority_label
        memoized_config_value(:@problem_priority_label) { I18n.t('ticket.priority') }
      end

      def problem_impact_label
        memoized_config_value(:@problem_impact_label) { I18n.t('admin.observer_rule.impact') }
      end

      def problem_impact_choices
        memoized_config_value(:@problem_impact_choices) { Itil::ProblemConstants.impact_list_name }
      end

      # Release module configuration methods with unified memoization
      def release_priority_choices
        memoized_config_value(:@release_priority_choices) { Itil::ReleaseConstants.priorities_list_name }
      end

      def release_status_label
        memoized_config_value(:@release_status_label) { I18n.t('ticket.status') }
      end

      def release_priority_label
        memoized_config_value(:@release_priority_label) { I18n.t('ticket.priority') }
      end

      def release_type_label
        memoized_config_value(:@release_type_label) { I18n.t('admin.observer_rule.release_type') }
      end

      def release_type_choices
        memoized_config_value(:@release_type_choices) { Itil::ReleaseConstants.release_type_list_name }
      end

      # Change module configuration methods with unified memoization
      def change_priority_choices
        memoized_config_value(:@change_priority_choices) { Itil::ChangeConstants.priorities_list_name }
      end

      def change_status_label
        memoized_config_value(:@change_status_label) { field_label(:status) }
      end

      def change_priority_label
        memoized_config_value(:@change_priority_label) { field_label(:priority) }
      end

      def change_type_label
        memoized_config_value(:@change_type_label) { field_label(:change_type) }
      end

      def change_type_choices
        memoized_config_value(:@change_type_choices) { Itil::ChangeTypeUtils.change_type_list_name }
      end

      def change_impact_label
        memoized_config_value(:@change_impact_label) { field_label(:impact) }
      end

      def change_impact_choices
        memoized_config_value(:@change_impact_choices) { Itil::ChangeConstants.impact_list_name }
      end

      def change_risk_label
        memoized_config_value(:@change_risk_label) { field_label(:risk) }
      end

      def change_risk_choices
        memoized_config_value(:@change_risk_choices) { Itil::ChangeConstants.risk_list_name }
      end

      # Cache clearing method for testing and maintenance
      def clear_field_config_cache
        initialize_field_config_cache
        @field_config_cache.clear
        # Clear memoized values using pattern matching
        clear_memoized_config_values
      end

      # Helper method to clear all memoized configuration values
      def clear_memoized_config_values
        instance_variables.each do |var|
          remove_instance_variable(var) if var.to_s.match?(/@(ticket_|problem_|release_|change_)/)
        end
      end

      # Method to get cache statistics for monitoring
      def field_config_cache_stats
        initialize_field_config_cache
        {
          size: @field_config_cache.size,
          keys: @field_config_cache.keys,
          memoized_vars: memoized_config_variables
        }
      end

      # Helper method to get memoized configuration variables
      def memoized_config_variables
        instance_variables.select { |var| var.to_s.match?(/@(ticket_|problem_|release_|change_)/) }
      end
    end
  end
end
