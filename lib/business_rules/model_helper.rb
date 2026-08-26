module BusinessRules::ModelHelper
  include BusinessRules::Constants

  # this should return an array of json rules.
  def fetch_rules(filter)
    query_string = "(module_type = ?) and (form_type = ? or form_type = ?) and (user_type = ? or user_type = ?) and (rule_type in (?) ) and state = ?"

    query_placeholder_values = [
      MODULE_TYPE[filter[:module_type]],
      FORM_TYPE[filter[:form_type]],
      FORM_TYPE[:both],
      USER_TYPE[filter[:user_type]],
      USER_TYPE[:both],
      RULE_FILTER[filter[:rule_type]],
      STATE[:active]
    ]

    if filter[:workspace_id]
      query_string = "#{query_string} and (workspace_id in (?) )"
      query_placeholder_values << filter[:workspace_id]
    end

    if filter[:module_type].eql?(:service_request)
      query_string.concat(" and item_id in (?)")
      query_placeholder_values.concat([filter[:item_id]])
    end

    result = Account.current.business_rules.where(query_placeholder_values.unshift(query_string))

    result = apply_form_flags(result, filter, MODULE_TYPE[filter[:module_type]])

    rules_array = []
    ordered_result = Workspace.ws_execution_rules_order(result, workspace_id: :asc, position: :asc)
    ordered_result.each do |br|
      rule = {
        id: br.id,
        actor: USER_TYPE.key(br.user_type),
        page: FORM_TYPE.key(br.form_type),
        condition: br.condition_data,
        action: br.action_data,
        reverse: br.reversible?,
        validation: br.validation?,
        item_id: br.item_id
      }
      rules_array << rule
    end
    return handle_overriding_reversals(rules_array)
  end

  def br_action_configured?(module_type, action_name, workspace_id, backend_rule = false)
    return unless Account.current.business_rules_enabled? && Account.current.br_system_action_enabled?
    rule_type = backend_rule ? RULE_FILTER[:server_side] : RULE_FILTER[:client_side]
    Account.current.business_rules.where(get_br_filter_condition(module_type, action_name, workspace_id, rule_type)).exists?
  end

  def br_action_resticted?(entity, action_name)
    options = {render: false, br_action_explicit_verify: action_name }
    validate_business_rules(:agent, :edit_form, {}, nil, entity, false, nil, options)
    entity.errors[:business_rules].any?
  end

  private

  def get_br_filter_condition(module_type, action_name, workspace_id, rule_type)
    ['module_type = ? AND workspace_id in (?) AND state = ? AND rule_type in (?) AND rule_data LIKE ?', BusinessRules::Constants::MODULE_TYPE[module_type], [Account.current.global_workspace_from_cache.display_id, workspace_id], STATE[:active], rule_type, "%#{action_name}%"]
  end

    # :handle_overriding_reversals handles situations as explained in https://freshworks.freshrelease.com/ws/FS/tasks/FS-40532
    # The outcome is to avoid the the overriding of previous actions on reversals

    # Strategy used:

    # If the rule doesn't need reversal, record the fields affected by the rule and the actions performed on them

    # If the rule has reversal, create two virtual rules replacing the original rule
    # Example:
    # For a given rule R with reversal true, create two rules as following
    #   1. R with reversal turned on and with fields, which have already been affected by reversal of previous rules, removed for each action
    #   2. R with reversal turned off

    def handle_overriding_reversals(rules_array, context = :model_helper)
      current_user_fields = requester_details(User.current)
      p_a_map = PerformedActionsMap.new
      keys = keys_for_ctx(context)

      rules_array.map do |rule|
        item_id = rule[keys[:item_id]]

        condition_data = rule.dig('condition_data', 'all') || rule.dig('condition_data', 'any') || rule.dig(:condition, 'all') || rule.dig(:condition, 'any')
        handle_restricted_user_fields(current_user_fields, condition_data)

        if !rule[keys[:validation_key]] && rule[keys[:reversal_key]]
          virtual_rule_with_reversal = rule.deep_dup

          virtual_rule_with_reversal.dig(*keys[:actions_array_key_chain]).each do |a|
            if p_a_map.key?(item_id, a["property"])
              a["name"] = a["name"] - p_a_map.value(item_id, a["property"])
              a["execute_on"].slice!(*a["name"]) if a["execute_on"].present?
            end
          end

          add_to_performed_actions(p_a_map, virtual_rule_with_reversal, keys)

          virtual_rule_without_reversal = rule.deep_dup
          virtual_rule_without_reversal[keys[:reversal_key]] = false

          [virtual_rule_with_reversal, virtual_rule_without_reversal]
        else
          rule
        end
      end.tap(&:flatten!)
    end

    def add_to_performed_actions(map, rule, keys)
      rule.dig(*keys[:actions_array_key_chain]).each do |a|
        map.add(rule[keys[:item_id]], a["property"], a["name"])
      end
      nil
    end

    def keys_for_ctx(ctx)
      keys = {}
      case ctx
      when :model_helper
        keys[:validation_key] = :validation
        keys[:reversal_key] = :reverse
        keys[:actions_array_key_chain] = [:action, "action"]
        keys[:item_id] = :item_id
      when :support_v2, :ember_br_api
        keys[:validation_key] = "is_validation"
        keys[:reversal_key] = "is_reversible"
        keys[:actions_array_key_chain] = %W(action_data action)
        keys[:item_id] = "item_id"
      end
      keys
    end

    def handle_custom_fields(br_rules, module_type, cf_name_prefix)
      current_user_fields = current_user_details
      br_rules.each do |br_rule|
        item_id = br_rule['item_id']
        set_sr_item_fields(item_id) if module_type == :service_request && item_id.present?
        action_data = br_rule.dig('action_data', 'action')
        br_rule['action_data']['action'] = transform_custom_field_name(module_type, cf_name_prefix, action_data, item_id) if action_data.present?
        condition_data = br_rule.dig('condition_data', 'all') || br_rule.dig('condition_data', 'any')
        handle_restricted_user_fields(current_user_fields, condition_data)
        cond_type = br_rule.dig('condition_data', 'all').present? ? 'all' : 'any'
        br_rule['condition_data'][cond_type] = transform_custom_field_name(module_type, cf_name_prefix, condition_data, item_id, true) if condition_data.present?
      end
    end

    # Helper method to evaluate the condition based on the filter type
    # rubocop:disable Metrics/CyclomaticComplexity, Cop/CopDisableFinder
    def evaluate_condition(field_value, condition)
      field_value = '' if field_value.nil?
      case condition['operator']
      when 'is'
        field_value == condition['value']
      when 'is_not'
        field_value != condition['value']
      when 'contains'
        field_value.include?(condition['value'])
      when 'does_not_contain'
        !field_value.include?(condition['value'])
      when 'is_empty'
        field_value.nil? || field_value.strip.empty?
      when 'is_not_empty'
        !field_value.nil? && !field_value.strip.empty?
      when 'starts_with'
        field_value.start_with?(condition['value'])
      when 'ends_with'
        field_value.end_with?(condition['value'])
      end
    end
    # rubocop:enable Metrics/CyclomaticComplexity, Cop/CopDisableFinder

    def handle_restricted_user_fields(current_user_fields, condition_data)
      return unless !Account.current.old_sandbox? && User.current
      user_fields = Account.current.contact_form.all_contact_fields
      contact_field_data = User.current.flexifield

      condition_data.each do |condition|
        contact_field = user_fields.find { |field| field.name == condition['name'] }
        next if contact_field.blank? || !%(current_user requester requested_for).include?(condition['evaluate_on']) || current_user_fields.key?(condition['name'])
        ff_field = contact_field.column_name
        condition[:satisfied] = evaluate_condition(contact_field_data[ff_field], condition)
      end
    end

    def handle_custom_fields_name(br_rules, module_type) # to convert field_names to api_names in BR
      br_rules.each do |br_rule|
        item_id = br_rule['item_id']
        set_sr_item_fields(item_id) if module_type == :service_request && item_id.present?
        action_data = br_rule.dig('action_data', 'action')
        br_rule['action_data']['action'] = transform_custom_field_name_to_api_name(module_type, action_data, item_id) if action_data.present?
        condition_data = br_rule.dig('condition_data', 'all') || br_rule.dig('condition_data', 'any')
        cond_type = br_rule.dig('condition_data', 'all').present? ? 'all' : 'any'
        br_rule['condition_data'][cond_type] = transform_custom_field_name_to_api_name(module_type, condition_data, item_id, true) if condition_data.present?
      end
    end

    def set_sr_item_fields(item_id)
      @service_item_field_names = []
      @service_item = memoized_srs(item_id)
      return if @service_item.blank?
      @service_item_dependent_fields = @service_item.flat_fields.each_with_object({}) do |field, hash|
        dependent_field_hash(field, hash) if field.dependent? && field.nested_level.eql?(1)
        @service_item_field_names << field.name
      end
    end

    def memoized_srs(item_id)
      @service_items ||= {}
      return @service_items[item_id] if @service_items.key?(item_id)

      @service_items[item_id] = Account.current.catalog_items.find_by(id: item_id)
    end

    def dependent_field_hash(field, hash)
      level1 = field.fields.first
      level2 = level1.fields.first if level1.present?
      hash[field.name] = [level1&.name, level2&.name]
    end

    def transform_custom_field_name(module_type, cf_name_prefix, data_array, item_id, is_condition = false)
      data_array.each do |data_hash|
        cf_choices = ms_field_choices(module_type, item_id, data_hash['name']) if is_condition && data_hash['value'].present?
        data_hash['value'] = id_to_value_convertion(data_hash, cf_choices) if cf_choices.present?
        data_hash['name'] = rename_field_name(data_hash['name'], cf_name_prefix, module_type, item_id)
        data_hash['value'] = transform_date_value(data_hash) if data_hash['operator'].eql?('is_in_the_range')
        # Line under this is added to support SR custom date field comparisons with another custom date field (Dynamic placeholder case)
        data_hash['value'] = rename_field_name(data_hash['value'].split('.').last, cf_name_prefix, module_type, item_id) if data_hash['placeholder'] && data_hash['value'].starts_with?('service_request.')
        data_hash['nested_levels'] = rename_field_name(data_hash['nested_levels'], cf_name_prefix, module_type, item_id) if data_hash['nested_levels'].present?
      end
    end

    def transform_custom_field_name_to_api_name(module_type, data_array, item_id, is_condition = false) # to convert field_names to api_names in BR
      data_array.each do |data_hash|
        data_hash['name'] = rename_field_name_to_api_name(data_hash['name'], module_type, item_id)
        data_hash['nested_levels'] = rename_field_name_to_api_name(data_hash['nested_levels'], module_type, item_id) if data_hash['nested_levels'].present?
      end
    end

    def transform_date_value(data_hash)
      return data_hash['value'] if data_hash['value'].is_a?(Array)
      date_array = data_hash['value'].split(' - ')
      date_array
    end

    def ms_field_choices(module_type, item_id, field_name)
      custom_multi_select_fields = if module_type == :service_request
        memoized_srs(item_id)&.multi_select_fields_for_api
      else
        (Workspace.current || Account.current).safe_send("#{module_type}_multi_select_fields_from_cache")
      end
      custom_multi_select_field = custom_multi_select_fields[field_name] if custom_multi_select_fields.present? # ms_fields condition value conversion
      cf_choices = (module_type == :service_request) ? custom_multi_select_field.choices.map { |c| [c.value, c.id] } : custom_multi_select_field.choices if custom_multi_select_field.present? && custom_multi_select_field.choices.present?
      cf_choices
    end

    def id_to_value_convertion(data_hash, field_choices)
      choices = Hash[field_choices.map { |i| [i[1].to_s, i[0]] }].freeze
      data_hash['value'].each_with_index do |value, index|
        data_hash['value'][index] = choices[value] || value
      end
    end

    def rename_field_name(name, cf_name_prefix, module_type, item_id = nil)
      if(name.is_a?(Array))
        name = name.map { |field_name| prefix_and_remove_acc_id(field_name, cf_name_prefix, module_type, item_id) }
      else
        name = prefix_and_remove_acc_id(name, cf_name_prefix, module_type, item_id)
      end
      name
    end

    def rename_field_name_to_api_name(name, module_type, item_id = nil) # to convert field_names to api_names in BR
      if(name.is_a?(Array))
        name = name.map { |field_name| remove_cf_and_acc_id(field_name, module_type, item_id) }
      else
        name = remove_cf_and_acc_id(name, module_type, item_id)
      end
      name
    end

    def sr_dependent_field_name(field_name, item_id)
      field_name = field_name.split(/[\s_-]/).join('_') # Replace - with _
      return field_name if item_id.blank? || @service_item_dependent_fields.blank?
      dep_field_names = @service_item_dependent_fields.values.compact
      dep_field_names = dep_field_names.flatten
      return field_name unless dep_field_names.include?(field_name)
      "cd_#{field_name.split('_')[1..-1].join('_')}"
    end

    def remove_cf_and_acc_id(field_name, module_type, item_id = nil) # to convert field_names to api_names in BR
      @nested_sub_level_fields ||= get_nested_sub_level_fields
      @multiselect_attachment_formula_field_names ||= fetch_ms_af_field_names(item_id)
      cf_present = @multiselect_attachment_formula_field_names.include?(field_name) ? false : true
      nested_sub_level = @nested_sub_level_fields.include?(field_name) ? true : false
      split_arr = field_name.split('_')
      if split_arr.last.to_i == Account.current.id
        field_name = cf_present ? "#{split_arr[1..-2].join('_')}" : "#{split_arr[0..-2].join('_')}"
      end
      field_name = "cd_#{field_name}" if nested_sub_level
      return field_name if (field_name =~ /^[0-9]/).nil? # if formatted field_name doesn't start with a number
      DIGIT_PREFIX + field_name
    end

    def get_nested_sub_level_fields
      @service_item_dependent_fields.values.compact.flatten
    end

    # Field names that use the same strip logic as multiselect/attachment/formula (cf_present: false) when converting to api_name.
    # Uses a single iteration on the item to compute multiselect + attachment + formula field names.
    def fetch_ms_af_field_names(item_id)
      memoized_srs(item_id).multiselect_attachment_formula_field_names.map(&:name)
    end

    def fetch_multi_select_dropdown_fields(item)
      fields = {}
      item.multi_select_dropdown_fields.each do |field|
        field_details = {}
        field.choices.each do |choice|
          field_details[choice.id] = choice.value
        end
        fields[field.api_name] = field_details
      end
      fields
    end

    def fetch_dependent_fields(item)
      fields = {}
      item.fields.each do |field|
        nested_fields = []
        if field.dependent?
          field.nested_fields.each do |nested_field|
            nested_fields.append(nested_field.api_name)
          end
          fields[field.api_name] = nested_fields
        end
      end
      fields
    end

    def prefix_and_remove_acc_id(field_name, cf_name_prefix, module_type, item_id = nil)
      return handle_sr_prefix(field_name, cf_name_prefix, item_id) if sr_custom_field?(module_type, field_name)
      split_arr = field_name.split('_')
      field_name = "#{cf_name_prefix}#{split_arr[0..-2].join('_')}" if split_arr.last.to_i == Account.current.id
      field_name
    end

    def sr_custom_field?(module_type, field_name)
      module_type.eql?(:service_request) && @service_item_field_names.include?(field_name)
    end

    def handle_sr_prefix(field_name, cf_name_prefix, item_id)
      field_name = sr_dependent_field_name(field_name, item_id)
      split_arr = field_name.split('_')
      field_name_start_with_number?(split_arr)
      range_end = field_name.ends_with?("_#{Account.current.id}") ? -2 : -1
      "#{cf_name_prefix}#{split_arr[0..range_end].join('_')}"
    end

    def field_name_start_with_number?(split_arr)
      split_arr.unshift('cd') if (split_arr.first =~ /^[0-9]/).eql?(0)
      split_arr[0] = 'cd' if split_arr.first.eql?('cf') && (split_arr.second =~ /^[0-9]/).eql?(0)
    end

    def business_rules_as_json(module_type, form_type, cf_name_prefix, user_type, item_ids = nil)
      rules = BusinessRuleBlueprint.render_as_json(filter_business_rules(module_type, form_type, user_type, item_ids), view: :public_api_show)
      rules = handle_overriding_reversals(rules, :ember_br_api)
      handle_custom_fields(rules, module_type, cf_name_prefix)
      rules
    end

    def filter_business_rules(module_type, form_type, user_type, item_ids = nil)
      filter = {
        module_type: MODULE_TYPE[module_type],
        form_type: [FORM_TYPE[form_type&.to_sym], FORM_TYPE[:both]],
        user_type: [USER_TYPE[user_type&.to_sym], USER_TYPE[:both]],
        rule_type: RULE_FILTER[:client_side]
      }
      filter.merge!(item_id: item_ids) if module_type.eql?(:service_request)
      result = Workspace.current.business_rules.by_status(:active).where(filter)

      result = apply_form_flags(result, params, filter[:module_type])

      Workspace.ws_execution_rules_order(result, workspace_id: :asc, position: :asc)
    end

    def apply_form_flags(result, filter, module_type)
      return result unless module_type.in?(MOVE_FORM_ACTION_SUPPORTED_MODULES)
      flags = NONE
      flags |= FLAGS[:has_default_form_action] if filter[:filter_by_default_form_action]
      flags |= FLAGS[:has_move_form_action] if filter[:filter_by_move_form_action]
      (flags > NONE) ? result.with_form_flags(flags) : result
    end

    def current_user_details
      return {} unless current_user
      current_user.as_blueprint(view: :support_business_rules)
    end

    def current_workspace_data(workspace)
      workspace = ::WorkspaceStrategies::Helpers::Workspace.fetch('get_client', workspace)
      view = ::WorkspaceService::Manager.get_service.fetch_view
      # For MSP accounts, the workspace should be a Client (which inherits from Workspace)
      ::WorkspaceBlueprint.render_as_hash(workspace, view: view)
    end

    def requester_details(user_id)
      requester = Account.current.users.find_by(id: user_id)
      return {} unless requester
      requester.as_blueprint(view: :support_business_rules)
    end
    # PerformedActionsMap will maintain the history of reversal fields scoped at an item level if item_id exists in the rule.
    # this is because multiple items can have fields with same name.

    class PerformedActionsMap
      def initialize
        @map = {}
      end

      def key?(item_id, property)
        scope(item_id).key?(property)
      end

      def value(item_id, property)
        scope(item_id).dig(property)
      end

      def add(item_id, property, new_value)
        current_value = value(item_id, property) || []

        scope(item_id).merge!(
          property => current_value.concat(new_value).tap(&:uniq!)
        )
      end

      private

      def scope(item_id)
        return @map unless item_id.present?

        @map[item_id.to_s] ||= {}
      end
    end
end
