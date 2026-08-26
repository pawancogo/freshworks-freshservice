# frozen_string_literal: true
module Itil::WorkflowConditionCentralMethods
  include Itil::WorkflowExpressionCentralMethods
  include Itil::BusinessObject::LegoUtil

  NORMAL_CHANGES = [:email, :name, :job_title, :time_zone, :language, :department_names, :from_email, :to_emails, :ticket_cc, :subject, :description, :subject_or_description,
                    :all_attachments, :ticket_type, :created_at, :department_name, :service_request_cost, :last_interaction, :inbound_count, :outbound_count, :tag_names,
                    :freddy_suggestion, :quantity, :cost, :stage, :delivery_time, :title, :note, :asset_tag, :priority, :impact, :urgency, :approval_status,
                    :change_type, :risk, :release_type, :author_type, :parser, :webrequest, :expression, :timer, :orchestration, :reader, :users_count, :contract_value, :usage, :last_used, :first_used, :allocated_date, :vip_user,
                    :first_name, :last_name, :phone, :mobile, :department_head, :change_department_head, :time_format, :resolution_notes_data, :wf_requester_responded_at, :wf_agent_responded_at, :requested_parent_catalog_item, :requested_parent_catalog_category, :item_category, :sub_category, :department_ids, :input, :subflow].freeze
  ITAM_ID_CHANGES = [:asset_types, :physical_subtypes]
  ITAM_DROPDOWN_CHANGES = [:impact, :device_type_id, :virtualsubtype_id]
  ID_CHANGES = ([:location, :reporting_manager_id, :group_id, :responder_id, :requested_catalog_categories, :wf_department_head, :wf_reporting_manager,
                :department_id, :owner_id, :location_id, :agent_id, :user_id, :ci_type_id, :wf_requester_groups, :associated_asset_ids, :impacted_service_ids, :workspace_id, :contract, :dept_ids,
                :group_ids, :group, :department, :role_ids, :requester_id, :locations, :cabs, :requested_catalog_items] + ITAM_ID_CHANGES).freeze
  MODULE_MAPPING = {requester: 'Requester fields', ticket: 'Ticket fields', configitem: 'Asset fields', problem: 'Problem fields',
                    change: 'Change fields', release: 'Release fields', ittask: 'Task fields', requester_for_fields: 'Requested For fields', application: 'Software fields', applicationuser: 'Software User fields', user: 'User fields', input: 'Input Data', subflow: 'Subflow'}
  FS_OBJECTS_MODULE_MAPPING = {ticket_fields: 'Ticket fields', change_fields: 'Change fields', problem_fields: 'Problem fields', release_fields: 'Release fields'}
  LOOP_MODULE_MAPPING = {itil_changes: 'Change fields', itil_change_causes: 'Change fields', itil_tasks: 'Task fields', tickets: 'Ticket fields'}
  DEVOPS_MODULE_MAPPING = { work_item: 'Work Item fields', pull_request: 'Pull Request fields' }
  WORKFLOW_NODES = %w(parser webrequest expression timer orchestration reader loop_block input subflow)
  LOOKUP_FIELDS = [:all_users, :agents, :requesters, :departments, :locations, :assets, :vendors, :agent_group, :cabs, :groups, :service_items]
  ITAM_ENTITIES = [:associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_asset_ids, :associated_d42_business_service_ids, :impacted_d42_business_service_ids]

  def build_condition_changes(node_changes)
    changes = {}
    @old_any = node_changes.dig(0, :any) || {}
    @new_any = node_changes.dig(1, :any) || {}
    @old_all = node_changes.dig(0, :all) || {}
    @new_all = node_changes.dig(1, :all) || {}
    @old_exp = node_changes.dig(0, :exp) || {}
    @new_exp = node_changes.dig(1, :exp) || {}
    old_val, new_val = (@old_exp.present? || @new_exp.present?) ? get_exp_match(changes) : get_match(@old_any, @new_any, @old_all, @new_all, changes)
    if @new_exp.present?
      changes.merge!(build_expression_changes(@new_exp, true))
    else
      changes.merge!(compare_conditions(old_val, new_val, 1))
    end
    changes
  end

  def compare_conditions(old_condition, new_condition, position)
    changes_hash = {}
    # update case is captured here.
    while old_condition.present? && new_condition.present? do
      condition_hash = if old_condition.dig(0, :name) != new_condition.dig(0, :name)
                         compare_condition_values(old_condition.shift, {}, position)
                       else
                         # In task workflow we can have release and task related fields having same name,
                         # hence multilevel key is used along with name field check.
                         (old_condition.dig(0, :multilevel_key).eql?(new_condition.dig(0, :multilevel_key)) ?
                             compare_condition_values(old_condition.shift, new_condition.shift, position) : compare_condition_values(old_condition.shift, {}, position))
                       end
      if condition_hash
        changes_hash.merge!(condition_hash)
        position += 1 unless position.blank?
      end
    end
    individual_changes(old_condition, position, changes_hash, true) # old changes which is delete case captured here.
    individual_changes(new_condition, position, changes_hash, false) # new changes where new entries are captured here.
    changes_hash
  end

  def individual_changes(condition_changes, position, changes_hash, old_changes)
    return unless condition_changes
    condition_changes.each do |value|
      condition_hash = (old_changes ? compare_condition_values(value, {}, position) : compare_condition_values({}, value, position))
      next unless condition_hash
      changes_hash.merge!(condition_hash)
      position += 1 unless position.blank?
    end
  end

  # rubocop:disable all
  def sanitize_loop_block_params(value)
    loop_data = workflow.subflow_defs.first.loop_data.with_indifferent_access
    if %w[reader parser].include?(loop_data['parent_type'])
      value[:parent_type] = loop_data['parent_type']
    elsif value[:name] == 'id' && %w[custom_multi_lookup custom_multi_select_dropdown].include?(value[:field_type])
      value[:name] = loop_data['name']
      unless loop_data['item_id'].nil?
        item = Account.current.catalog_items.active.find_by(id: loop_data['item_id'])
        field = item.all_custom_fields.detect { |f| f.name == value[:name] }
        @picklist_choices = field.picklist_values if value[:field_type] == 'custom_multi_select_dropdown'
        value[:data_source] = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source].to_s if value[:field_type] == 'custom_multi_lookup'
      end
      value[:getter] = 'multi_select_fields' if value[:getter].nil? && value[:module] != 'service_catalog'
    elsif value[:name] != 'id' && !%w[custom_multi_lookup custom_multi_select_dropdown].include?(value[:field_type])
      value[:parent_type] = ''
      value[:multilevel_key] = MODULE_MAPPING[loop_data['evaluate_on'].to_sym].dup
      value[:multilevel_key] = LOOP_MODULE_MAPPING[loop_data['name'].to_sym].dup if %w[itil_tasks itil_changes itil_change_causes tickets].include?(loop_data['name'])
      @parent_mod_id = Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[loop_data['parent_type'].to_sym] if loop_data['name'] == 'itil_tasks'
    elsif value[:getter].nil? && %w[custom_multi_lookup custom_multi_select_dropdown].include?(value[:field_type]) && value[:module] != 'service_catalog'
      value[:getter] = 'multi_select_fields'
      value[:multilevel_key] = LOOP_MODULE_MAPPING[loop_data['name'].to_sym].dup if %w[itil_change_causes tickets].include?(loop_data['name'])
    end
    value
  end

  def sanitize_subflow_params(value)
    value[:name] = value[:name].split('.').first if value.dig(:field_type) == 'nested_field'
    value[:field_type] = 'custom_dropdown' if value.dig(:field_type) == 'dropdown'
    if value[:parent_type] == 'input'
      field = workflow.subflow_defs.first.input_data.find { |key| key[:key] == value[:name] }
    elsif value[:parent_type] == 'subflow'
      subflow = workflow.nodes.subflows.find_by(wf_node: value[:evaluate_on]).node_mapping.workflow
      field = subflow.subflow_defs.first.output_data.find { |key| key[:key] == value[:name] }
    end
    # Check if field exists before trying to access fs_object to avoid NoMethodError when field is not found
    unless field&.dig(:fs_object).nil?
      value[:name] = field.dig(:fs_object, 'value')
      value[:name] = 'associated_asset_ids' if field.dig(:fs_object, 'name').eql?('assets')
      value[:name] = value[:lookup_type] if %w[requesters agents departments groups service_items cabs].include?(field.dig(:fs_object, 'name'))
      value[:name] = 'locations' if field.dig(:fs_object, 'name').eql?('locations')
      value[:name] = value[:lookup_type] if value[:lookup_type].eql?('custom_object')
      value[:multilevel_key] = MODULE_MAPPING[:subflow].dup if value[:parent_type] == 'subflow'
      value[:parent_type] = ''
      value[:multilevel_key] = FS_OBJECTS_MODULE_MAPPING[field.dig(:fs_object, 'name').to_sym].dup if %w[status urgency impact priority change_type risk release_type].include?(value[:name])
    end
    value
  end

  def sanitize_condition_params(value)
    return value if value.empty?
    return sanitize_loop_block_params(value) if value.dig(:parent_type) == 'loop_block'
    return sanitize_subflow_params(value) if %w[input subflow].include?(value.dig(:parent_type))
    value
  end
  # rubocop:enable all

  def compare_condition_values(old_value, new_value, position)
    begin
      condition_changes = {}
      old_value = sanitize_condition_params(old_value) if Account.current.er_subflow_list?
      new_value = sanitize_condition_params(new_value) if Account.current.er_subflow_list?
      condition_name = old_value[:name] || new_value[:name]
      condition_name = old_value[:parent_type] || new_value[:parent_type] if WORKFLOW_NODES.include?(old_value.dig(:parent_type)) || WORKFLOW_NODES.include?(new_value.dig(:parent_type))
      target_condition_name = condition_name.to_sym
      old_value[:multilevel_key]&.gsub!('Fields', 'fields')
      new_value[:multilevel_key]&.gsub!('Fields', 'fields')
      target_condition_name, target_condition_changes = get_target_condition_changes(target_condition_name, old_value, new_value, condition_name)
      return unless target_condition_changes.present?
      title = (position.blank? ? target_condition_name : "#{position}_#{target_condition_name}".to_sym)
      condition_changes[title] = target_condition_changes
      condition_changes
    rescue => e
      NewRelic::Agent.notice_error(e, {account_id: Account.current&.id, message: "error in condition node payload for sub-condition #{condition_name} - #{e.message}"})
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/AbcSize
  def get_target_condition_changes(target_condition_name, old_value, new_value, condition_name)
    value = new_value.presence || old_value.presence
    return devops_target_condition_changes(target_condition_name, old_value, new_value) if DEVOPS_MODULE_MAPPING.key(value[:multilevel_key]).present?
    return nil, nil unless MODULE_MAPPING.key(value[:multilevel_key]).present? || WORKFLOW_NODES.include?(value[:parent_type])
    case target_condition_name
    when *NORMAL_CHANGES
      target_condition_changes = get_changes(old_value, new_value)
    when *ID_CHANGES
      target_condition_changes = get_changes(old_value, new_value, field_changes(old_value, new_value, condition_name))
    when :status
      type = MODULE_MAPPING.key(value[:multilevel_key])
      target_condition_changes = get_changes(old_value, new_value, get_conditional_status(old_value, new_value, type))
    when :state
      type = MODULE_MAPPING.key(value[:multilevel_key])
      target_condition_changes = get_changes(old_value, new_value, get_conditional_state(old_value, new_value, type))
    when :type
      type = MODULE_MAPPING.key(value[:multilevel_key])
      target_condition_changes = get_changes(old_value, new_value, get_conditional_type(old_value, new_value, type))
    when :publisher
      type = MODULE_MAPPING.key(value[:multilevel_key])
      target_condition_changes = get_changes(old_value, new_value, get_conditional_publisher(old_value, new_value, type))
    when :source
      type = MODULE_MAPPING.key(value[:multilevel_key])
      if @module_type == :applicationuser
        target_condition_changes = get_changes(old_value, new_value, get_conditional_source(old_value, new_value, type))
      else
        target_condition_changes = get_changes(old_value, new_value, get_ticket_source(old_value, new_value))
      end
    when :category
      type = MODULE_MAPPING.key(value[:multilevel_key])
      if @module_type == :applicationuser
        target_condition_changes = get_changes(old_value, new_value, get_conditional_category(old_value, new_value, type))
      else
        target_condition_changes = get_nested_changes(old_value, new_value, target_condition_name)
      end
    when :software_name
      target_condition_changes = get_application_changes(old_value, new_value, field_changes(old_value, new_value, condition_name))
    when :requested_catalog_items
      # requested catlog items call compare_conditions recursively if any subconditions are configured.
      target_condition_changes = get_catalog_changes(old_value, new_value, field_changes(old_value, new_value, condition_name))
    when :due_by, :end_of_life
      target_condition_changes = get_nested_changes(old_value, new_value, target_condition_name)
      target_condition_changes[:field_name] = target_condition_name.eql?(:due_by) ? I18n.t('ticket_fields.form_fields.due_date') : I18n.t('ci_type_fields.default_end_of_life')
    when :associated_journey
      target_condition_changes = get_changes_from_api(old_value, new_value, field_changes_from_api(old_value, new_value, condition_name))
    when :custom_object
      target_condition_changes = Account.current.er_subflow_list? ? get_custom_object_changes(old_value, new_value) : {}
    when *ITAM_ENTITIES # This block will be executed only when itam_powered_from_device42 is enabled and any ITAM_ENTITIES are selected.
      target_condition_changes = get_changes(old_value, new_value, field_changes_from_inventory(old_value, new_value, condition_name))
    else
      # For custom_fields
      filter = value[:field_type].to_s
      target_condition_changes = get_nested_changes(old_value, new_value, target_condition_name) if value.present? && (filter.include?('custom_') || filter.include?('nested_field'))
    end
    return target_condition_name, target_condition_changes
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/AbcSize

  def devops_target_condition_changes(target_condition_name, old_value, new_value)
    target_condition_changes = get_changes(old_value, new_value)
    target_condition_changes[:aggregate_condition] = [old_value[:aggregate_condition], new_value[:aggregate_condition]] unless old_value[:aggregate_condition].blank? && new_value[:aggregate_condition].blank?
    [target_condition_name, target_condition_changes]
  end

  def field_changes(old_value, new_value, condition_name)
    if old_value[:value] == new_value[:value]
      value_changes = get_field_changes(nil, new_value[:value], condition_name.to_sym)
      value_changes = value_changes[:name][1] if value_changes.present?
    else
      value_changes = get_field_changes(old_value[:value], new_value[:value], condition_name.to_sym)
    end
    value_changes
  end

  def field_changes_from_api(old_value, new_value, condition_name)
    if old_value[:value] == new_value[:value]
      value_changes = get_field_changes_from_api(nil, new_value[:value], condition_name.to_sym)
      value_changes = value_changes[:name][1] if value_changes.present?
    else
      value_changes = get_field_changes_from_api(old_value[:value], new_value[:value], condition_name.to_sym)
    end
    value_changes
  end

  # Fetches the display name changes for inventory entity fields by comparing old and new values.
  #
  # This method is used to generate human-readable audit logs or change logs for inventory-related fields
  # in workflow conditions. It determines if the value has changed, and if so, fetches the display names
  # for the old and new values (IDs) from an D42 (via get_field_changes_from_inventory).
  #
  # @param old_value [Hash] The previous value hash for the field
  # @param new_value [Hash] The new value hash for the field.
  # @param condition_name [Symbol] The name of the inventory field/entity (e.g., :associated_d42_device_ids).
  # @return [Hash, nil] Returns a hash with the name changes, or nil if no change.
  def field_changes_from_inventory(old_value, new_value, condition_name)
    if old_value[:value] == new_value[:value]
      value_changes = get_field_changes_from_inventory(nil, new_value[:value], condition_name.to_sym)
      value_changes = value_changes[:name][1] if value_changes.present?
    else
      value_changes = get_field_changes_from_inventory(old_value[:value], new_value[:value], condition_name.to_sym)
    end
    value_changes
  end

  def get_changes(old_value, new_value, value_change = nil)
    return unless check_changes(old_value, new_value)
    changes = get_operator_changes(old_value, new_value)
    if value_change
      changes[:value] = (value_change.is_a?(Array) ? value_change : build_value_hash(value_change[:name][0], value_change[:name][1]))
    else
      changes[:value] = build_value_hash(old_value[:value].presence, new_value[:value].presence)
    end
    changes
  end

  def get_custom_object_changes(old_value, new_value)
    return unless check_changes(old_value, new_value) || !old_value.dig(:bo_id).eql?(new_value.dig(:bo_id))
    changes = get_operator_changes(old_value, new_value)
    changes[:value] = build_value_hash(old_value, new_value)
    changes
  end

  def get_changes_from_api(old_value, new_value, value_change)
    return unless check_changes(old_value, new_value)
    changes = get_operator_changes(old_value, new_value)
    changes[:value] = build_value_hash(value_change[:name][0], value_change[:name][1])
    changes
  end

  def get_nested_changes(old_value, new_value, condition_name)
    return unless check_changes(old_value, new_value) || !old_value.dig(:nested_rules).eql?(new_value.dig(:nested_rules))
    changes = get_operator_changes(old_value, new_value)
    changes[:value] = nested_value(old_value, new_value, condition_name, changes)
    changes[:field_name] = get_field_name(condition_name, changes) if condition_name && changes[:field_name].blank?
    changes
  end

  def get_field_name(condition_name, changes) # Override this method.
    custom_field_name_for_module(condition_name.to_s, changes[:multilevel_key])
  end

  def nested_value(old_value, new_value, condition_name, changes)
    if changes[:getter]&.eql?('lookup_field')
      get_lookup_value(old_value, new_value, changes) unless old_value[:value].nil? && new_value[:value].nil?
    elsif (changes[:getter] == 'multi_select_fields' && [old_value[:field_type], new_value[:field_type]].include?('custom_multi_lookup')) || (changes[:getter] == 'lookup_fields' && [old_value[:field_type], new_value[:field_type]].include?('custom_lookup'))
      lookup_field_values(old_value) if old_value.present?
      lookup_field_values(new_value) if new_value.present?
      build_value_hash(old_value[:value], new_value[:value])
    elsif changes[:getter]&.eql?('multi_select_fields') || changes[:getter]&.eql?('multi_select_field')
      new_value.delete(:value) if new_value[:value]&.empty?
      old_value.delete(:value) if old_value[:value]&.empty?
      build_value_hash(old_value[:value], new_value[:value], changes)
    elsif !old_value.dig(:nested_rules).eql?(new_value.dig(:nested_rules))
      build_value_hash(get_nested_category_values(old_value, :value, :nested_rules), get_nested_category_values(new_value, :value, :nested_rules))
    elsif old_value.key?(:rhs_parent_value) || new_value.key?(:rhs_parent_value)
      old_val = old_value.key?(:rhs_parent_value) ? old_value.key?(:sr_fields) ? old_value.dig(:sr_fields).first[1].dig(:name) : old_value.dig(:rhs_multilevel_label) : category_value(old_value.dig(:value))
      new_val = new_value.key?(:rhs_parent_value) ? new_value.key?(:sr_fields) ? new_value.dig(:sr_fields).first[1].dig(:name) : new_value.dig(:rhs_multilevel_label) : category_value(new_value.dig(:value))
      build_value_hash(old_val, new_val)
    elsif @module_type != :configitem
      build_value_hash(category_value(old_value[:value]) , category_value(new_value[:value]))
    else
      get_asset_customfield_changes(old_value, new_value, condition_name, changes)
    end
  end

  def get_lookup_value(old_value, new_value, changes)
    condition_name = changes[:data_source].to_sym
    case condition_name
    when *LOOKUP_FIELDS
      value_change = field_changes(old_value, new_value, condition_name)
      (value_change.is_a?(Array) ? value_change : build_value_hash(value_change[:name][0], value_change[:name][1]))
    end
  end

  def get_asset_customfield_changes(old_value, new_value, condition_name, changes)
    return build_value_hash(category_value(old_value[:value]) , category_value(new_value[:value])) if condition_name.eql?(:end_of_life)
    field_type_from_db, changes[:field_name] = custom_field_type_and_label_for_module(condition_name)
    field_type =  old_value[:field_type] || new_value[:field_type] || field_type_from_db
    return unless field_type.to_s.include?('custom_') || field_type == 'nested_field'
    changes[:id] = [old_value[:value], new_value[:value]]
    get_condition_asset_changes(old_value[:value], new_value[:value], field_type_from_db)
  end

  # rubocop:disable Metrics/AbcSize
  def get_condition_asset_changes(old_val, new_val, field_name)
    default_hash = {'' => I18n.t('none'), '--' => I18n.t('any_val.any')}
    case field_name
    when 'default_vendor', 'default_aws_account', 'default_domain', 'default_product'
      table_name = get_asset_table_names(field_name)
      return fetch_field_name_for_ids(nil, new_val, table_name, default_hash)[1] if old_val.eql?(new_val)
      values = fetch_field_name_for_ids(old_val, new_val, table_name, default_hash)
      build_value_hash(values[0], values[1])
    when 'default_aws_region'
      return get_default_aws_region(default_hash, new_val) if old_val.eql?(new_val)
      build_value_hash(get_default_aws_region(default_hash, old_val), get_default_aws_region(default_hash, new_val))
    when 'default_asset_state'
      ids = [old_val, new_val].flatten.compact - default_hash.keys
      asset_states = Hash[account.ci_asset_states.where(state_id: ids.map(&:to_i)).pluck(:state_id, :name)]
      return get_default_asset_state(default_hash, asset_states, new_val) if old_val.eql?(new_val)
      build_value_hash(get_default_asset_state(default_hash, asset_states, old_val), get_default_asset_state(default_hash, asset_states, new_val))
    else
      build_value_hash(category_value(old_val) , category_value(new_val))
    end
  end
  # rubocop:enable Metrics/AbcSize

  def get_default_aws_region(default_hash, values)
    return unless values.present?
    return default_hash[values] || Itil::AwsConstants::REGION_NAMES_BY_ID[values.to_i] unless values.is_a?(Array)
    values.map { |value| (default_hash[value].present? ? default_hash[value] : Itil::AwsConstants::REGION_NAMES_BY_ID[value.to_i]) }
  end

  def get_default_asset_state(default_hash, asset_states, values)
    return unless values.present?
    return default_hash[values] || get_asset_state_trans(asset_states, values) unless values.is_a?(Array)
    values.map { |value| (default_hash[value].present? ? default_hash[value] : get_asset_state_trans(asset_states, value)) }
  end

  def get_catalog_changes(old_value, new_value, value_change)
    return unless check_changes(old_value, new_value) || old_value[:subconditions] != new_value[:subconditions]
    changes = get_operator_changes(old_value, new_value)
    changes[:value] = (value_change.is_a?(Array) ? value_change : build_value_hash(value_change[:name][0], value_change[:name][1]))
    changes[:subconditions] = get_subcondition_changes(old_value, new_value) if old_value[:subconditions] != new_value[:subconditions]
    changes
  end

  def get_application_changes(old_value, new_value, value_change)
    return unless check_changes(old_value, new_value) || old_value[:subconditions] != new_value[:subconditions]
    changes = get_operator_changes(old_value, new_value)
    changes[:value] = (value_change.is_a?(Array) ? value_change : build_value_hash(value_change[:name][0], value_change[:name][1]))
    changes[:subconditions] = get_application_usage_subcondition_changes(old_value, new_value) if old_value[:subconditions] != new_value[:subconditions]
    changes
  end

  # rubocop:disable all
  def convert_custom_object_id_to_value(value)
    lego_entity = load_bo(value[:bo_id])
    return "" if lego_entity.nil?
    response = fetch_multiple_lego_records(lego_entity.id, value[:value])
    field_name = fetch_entity_id_field(lego_entity)
    response.data.reduce('') do |reduced, record|
      field_value = record.instance_variable_get(:@data)[field_name.to_sym]
      if reduced.empty?
        reduced + field_value.to_s
      else
        reduced + ", " + field_value.to_s
      end
    end
  end
  # rubocop:enable all

  def build_value_hash(old_val, new_val, diff = {})
    return new_val if old_val.eql?(new_val)
    changes = {}
    if %w[multi_select_fields multi_select_field].include?(diff.dig(:getter))
      module_name = MODULE_MAPPING.key(diff[:multilevel_key])
      changes[:old] = convert_ids_to_values(old_val, module_name)
      changes[:new] = convert_ids_to_values(new_val, module_name)
    elsif Account.current.er_subflow_list? && old_val.is_a?(Hash) && new_val.is_a?(Hash) && [old_val[:name], new_val[:name]].include?("custom_object")
      changes[:old] = convert_custom_object_id_to_value(old_val)
      changes[:new] = convert_custom_object_id_to_value(new_val)
    else
      changes[:old] = old_val
      changes[:new] = new_val
    end
    changes
  end

  def custom_field_name_for_module(condition_name, type)
    module_name = MODULE_MAPPING.key(type)
    case module_name
    when :ticket, :problem, :change, :release
      if condition_name.eql?('category')
        item = account.send("#{module_name}_fields").category_field
      else
        col = all_lookup_fields?(condition_name.to_s) ? Itil::MultiselectMethods::MS_MODULE_COL[module_name.to_s] : 'name'
        item = account.safe_send("#{module_name}_fields_from_cache").detect { |field| field.safe_send(col).eql?(condition_name.to_s) }
      end
    when :requester
      item = account.contact_form.public_contact_fields_from_cache.detect { |cnf| cnf.name == condition_name }
    when :configitem
      item = account.ci_type_fields.find_by(name: condition_name)
    end
    return unless item.present?
    RailsFullSanitizer.sanitize(item.label)
  end

  def get_operator_changes(old_value, new_value)
    changes = new_value.presence || old_value.presence
    changes = changes.slice(:multilevel_key, :operator, :value, :field_name, :getter, :data_source, :multilevel_label, :aggregate_condition)
    changes[:operator] = [old_value[:operator] , new_value[:operator]] if old_value[:operator] != new_value[:operator]
    changes
  end

  def get_application_usage_subcondition_changes(old_value, new_value)
    keys = [old_value[:subconditions]&.keys, new_value[:subconditions]&.keys].uniq.flatten.compact
    keys_name = fetch_field_name_for_ids([], keys.map { |key| key.to_s }, 'cmdb_applications').uniq.flatten.compact
    compare_subconditions(keys, keys_name, old_value, new_value)
  end

  def get_subcondition_changes(old_value, new_value)
    keys = [old_value[:subconditions]&.keys, new_value[:subconditions]&.keys].uniq.flatten.compact
    keys_name = fetch_field_name_for_ids([], keys.map { |key| key.to_s }, 'catalog_items').uniq.flatten.compact
    compare_subconditions(keys, keys_name, old_value, new_value)
  end

  def compare_subconditions(keys, keys_name, old_value, new_value)
    changes = {}
    keys.each do |key|
      value = compare_conditions(get_label(key, old_value), get_label(key, new_value), 1)
      next if value.blank?
      changes[keys_name[keys.index(key)]] = value
    end
    changes
  end

  def get_ticket_source(old_value, new_value)
    return ticket_source_array_checker(new_value[:value]) if old_value[:value] == new_value[:value]
    changes = {}
    changes[:id] = [old_value[:value], new_value[:value]]
    changes[:name] = [ticket_source_array_checker(old_value[:value]), ticket_source_array_checker(new_value[:value])]
    changes
  end

  def ticket_source_array_checker(field_value)
    return if field_value.nil?
    field_value.is_a?(Array) ? field_value.map { |value| ticket_source(value) } : [ticket_source(field_value)]
  end

  def get_label(key, value)
    values = value.dig(:subconditions, key)
    values.each do |hash|
      if hash[:field_type].eql?('custom_multi_select_dropdown')
        hash[:value] = catalog_ms_values(key, hash[:value])
      end
      hash[:value] = stage_values(key, hash[:value]) if hash[:name].eql?('stage') && hash[:value].present?
      field_name = catalog_item_custom_field_label(key, hash[:name])
      hash[:field_name] = field_name || hash[:name]
      hash[:field_type] = ['custom_field']
      hash[:multilevel_key] = value[:multilevel_key]
    end
    values
  end

  def stage_values(key, values)
    catalog_item = account.catalog_items.find_by(id: key.to_s)
    return if catalog_item.blank?
    stages = catalog_item.stage_names_by_key
    values.each_with_object([]) do |val, arr|
      arr << stages[val.to_i]
    end
  end

  def catalog_ms_values(key, values)
    ms_data = {}
    account&.catalog_items.active.visible.find_by(id: key.to_s)&.multi_select_dropdown_fields.each do |field|
      ms_data = field.admin_choices.each_with_object({}) { |k, hash| hash[k[:id]] = k[:value] }
    end
    choices_list = []
    values ||= []
    values.each { |val| choices_list << (ms_data[val] || -1) }
    return choices_list
  end

  def catalog_item_custom_field_label(key, name)
    fields = account.catalog_items.active.visible.find_by(id: key.to_s)&.fs_visible_fields if key.present?
    return if fields.blank?
    custom_labels = {}
    fields.each do |field|
      custom_labels[field.name] = RailsFullSanitizer.sanitize(field.label)
    end
    custom_labels[name.to_s].presence
  end

  def category_value(value)
    category_hash = {'--' => I18n.t('any_val.any'), '' => I18n.t('none')}
    (value.is_a?(Array) ? (value.collect! { |nested_category| category_value(nested_category) }) : (category_hash.key?(value) ? category_hash[value] : value)) if value
  end

  def check_changes(old_value, new_value)
    [:value, :operator, :aggregate_condition].each do |key|
      return true if old_value[key] != new_value[key]
    end
    false
  end

  def get_match(old_any, new_any, old_all, new_all, changes)
    if !old_any.blank? && !new_all.blank?
      changes[:match] = %w[any all]
      return old_any, new_all
    elsif !old_all.blank? && !new_any.blank?
      changes[:match] = %w[all any]
      return old_all, new_any
    elsif old_all.blank? && new_all.blank?
      changes[:match] = [nil, 'any'] if old_any.blank?
      return old_any, new_any
    else
      changes[:match] = [nil, 'all'] if old_all.blank?
      return old_all, new_all
    end
  end

  def get_exp_match(changes)
    return cond_exp_matches(changes) if @old_all.present? || @new_all.present? || @old_any.present? || @new_any.present?
    changes[:match] = [nil, 'exp'] if @old_exp.blank?
    return @old_exp, @new_exp
  end

  def cond_exp_matches(changes)
    [:any, :all].each do |type|
      next if type == :any && (@new_all.present? || @old_all.present?)
      set_cond_match(type, changes)
      return {}, matched_new_value
    end
  end

  def matched_new_value
    @new_exp.presence || @new_any.presence || @new_all.presence
  end

  def set_cond_match(type, changes)
    if @new_exp.present?
      changes[:match] = [type.to_s, 'exp']
    elsif @old_exp.present?
      changes[:match] = ['exp', type.to_s]
    end
  end
end
