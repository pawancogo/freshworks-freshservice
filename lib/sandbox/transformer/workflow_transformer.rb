class Sandbox::Transformer::WorkflowTransformer
  include Sandbox::Utils
  include Itil::BusinessObject::BoConstants
  include Sandbox::Lego::Utils

  def transform_data(hash_data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    current_account = Account.current
    ActsAsTenant.with_tenant current_account do
      unless Thread.current[:v2_diff]
        transform_workflow(hash_data) if @mod.eql?(WORKFLOW_MODEL)
        transform_event_data(hash_data) if @mod.eql?(WORKFLOW_EVENT_MODEL)
        transform_node_data(hash_data) if @mod.eql?(WORKFLOW_NODE_MODEL)
        transform_position(hash_data) if !Thread.current[:account_clone] && (@mod.eql?(WORKFLOW_MODEL) && @operation.eql?(OPERATION_ADDED))
      end
    end
  end

  def transform_diff_calculation_data(hash_data)
    transform_hash_info(hash_data, Account.current.id, Account.current.prod_account_id)
  end

  def transform_pre_creation_data(hash_data)
    if Thread.current[:account_clone]
      transform_hash_info(hash_data)
    else
      transform_hash_info(hash_data, sb_util_prod_acc_id, Account.current.id)
    end
  end

  # this transformation is used to removed archive case and conflict cases as conflict case is unsolvable in this case
  def transform_diff_creation_data(diff_hash,model_class)
    model_class = WORKFLOW_MODEL
    workflow_data = diff_hash[WORKFLOW_MODEL.underscore]
    return diff_hash if workflow_data.nil?
    workflow_data[OPERATION_SYNC_ERROR] ||= {}
    @non_archieve_workflow = active_workflow_ids
    @config_updated_wfs = []
    @deleted_nodes = {}
    map_deleted_nodes_to_parent(diff_hash)
    parent_id_map, discard_workflow = generate_parent_id_mapping(workflow_data)
    discard_workflow = handle_conflict_data(workflow_data, parent_id_map, discard_workflow)
    delete_dependent_module_data(diff_hash, discard_workflow)
    diff_hash
  end

  private

  def transform_workflow(hash_data)
    module_name = Workflow::WF_MODULES_LIST_INVERTED[hash_data[:module_id]]&.to_sym
    transform_asset_type_id(hash_data) if module_name.eql?(:configitem)
    hash_data
  end

  def transform_asset_type_id(hash_data)
    workflow_asset_type = hash_data[:additional_config][:asset_type_id]
    hash_data[:additional_config][:asset_type_id] = @import_mapper_info[CMDB_CI_TYPE_MODEL.to_sym][workflow_asset_type] if @import_mapper_info.dig(CMDB_CI_TYPE_MODEL.to_sym, workflow_asset_type).present?
  end

  def transform_hash_info(hash_data, from_acc_id = nil, to_acc_id = nil)
    begin
      if @mod.eql?(WORKFLOW_NODE_MODEL)
        data = hash_data["data"]
        node_type = Workflow::WORKFLOW_CONSTANTS.detect{|k,v| hash_data["wf_node"].in?(v)}[0]
        list = node_type.eql?(:condition) ? data.values[0] : data[:actions]
        if node_type.eql?(:condition)
          list = data.values[0]
        elsif node_type.eql?(:reader)
          list = data.values[0]
        elsif node_type.eql?(:action)
          list = data[:actions]
          execute_on = data[:target].to_sym
        end
        list.each do |item|
          if node_type.eql?(:reader)
            transform_reader_creation_data(item, from_acc_id, to_acc_id)
          else
            transform_name(item, :rule_type, execute_on)
            transform_rhs_name(item, :rule_type, node_type, nil)
            transform_lookup_data(item) if node_type.eql?(:action) && (item.dig(:lookup_data).present? || (item[:email_to].is_a?(Hash) && item.dig(:email_to, 'lookup_data').present?))
            transform_sc_acc_id(item, from_acc_id, to_acc_id) unless Thread.current[:account_clone]
          end
        end
      end
    rescue => e
      Rails.logger.error("Error in transforming workflow hash info #{e.class} \nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}")
    end
    hash_data
  end

  def transform_reader_creation_data(item, from_acc_id, to_acc_id)
    if to_acc_id.present? && item.key?(:parent_value) && item[:parent_value].eql?('service_request_fields')
      item[:value] = replace_name_acc_id(item[:value], from_acc_id, to_acc_id)
    elsif item.key?(:parent_value)
      item[:value] = get_name(item[:value])
    end
    handle_reader_nested_fields_creation(item, from_acc_id, to_acc_id) if item.key?(:parent_value) && item.key?(:nested_rules)
  end

  def handle_reader_nested_fields_creation(item, from_acc_id, to_acc_id)
    item[:nested_rules].each do |nest|
      nest[:name] = replace_name_acc_id(nest[:name], from_acc_id, to_acc_id)
      nest[:column_name] = replace_name_acc_id(nest[:column_name], from_acc_id, to_acc_id) if nest[:column_name].present?
    end
  end

  def transform_event_data(hash_data)
    current_account = Account.current
    begin
      event_list = hash_data[:data][:events]
      transform_workflow_id(hash_data) if Account.current.sandbox_v3?
      workflow_id =  @operation.eql?(OPERATION_ADDED) ? hash_data[:workflow_id] : Workflow::WorkflowEvent.find(@id).workflow_id
      workflow = current_account.all_workflows.find(workflow_id)
      module_name = Workflow::WF_MODULES_LIST_INVERTED[workflow.module_id].to_sym
      event_list.each do |item|
        transform_event_name(item, :field_type, module_name)
        handle_asset_event_nested_fields(item) if module_name.eql?(:configitem) && item[:field_type].eql?('nested_field')
        transform_event_values(item, module_name)
      end
    rescue => e
      Rails.logger.error("Error in transforming workflow event info #{e.class} \nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}")
    end
    hash_data
  end

  def transform_workflow_id(hash_data)
    old_workflow_id = hash_data[:workflow_id]
    new_workflow_id = @import_mapper_info[:"Workflow::WfBase"][old_workflow_id] if @import_mapper_info[:"Workflow::WfBase"][old_workflow_id].present?
    hash_data[:workflow_id] = new_workflow_id if old_workflow_id.present? && new_workflow_id.present?
    hash_data
  end

  def transform_workflow_event_id(hash_data)
    old_event_id = hash_data[:wf_event_id]
    new_event_id = @import_mapper_info[:"Workflow::WorkflowEvent"][old_event_id] if @import_mapper_info[:"Workflow::WorkflowEvent"][old_event_id].present?
    hash_data[:wf_event_id] = new_event_id if new_event_id.present? && old_event_id.present?
    hash_data
  end

  def transform_node_data(hash_data)
    data = hash_data[:data]
    return unless data.present?
    if @operation.eql?(OPERATION_ADDED)
      transform_workflow_event_id(hash_data)
      workflow = Workflow::WorkflowEvent.find(hash_data[:wf_event_id]).workflow
      node_type = Workflow::WORKFLOW_CONSTANTS.detect{|k,v| hash_data[:wf_node].in?(v)}[0]
    else
      node = Workflow::WorkflowNode.find(@id)
      node_type = Workflow::WORKFLOW_CONSTANTS.detect{|k,v| node.wf_node.in?(v)}[0]
      workflow = hash_data[:wf_event_id].present? ? Workflow::WorkflowEvent.find_by(id: hash_data[:wf_event_id], account_id: Account.current.id).workflow : node.event.workflow
    end
    return if node_type.eql?(:condition) && data.key?(:exp)
    module_name = Workflow::WF_MODULES_LIST_INVERTED[workflow.module_id].to_sym
    list = nil
    args = {}
    if node_type.eql?(:condition)
      list = data.values[0]
    elsif node_type.eql?(:reader)
      list = data.values[0]
      args = { evaluate_on: data[:evaluate_on] }
    elsif node_type.eql?(:webrequest)
      transform_credential_id(data)
    elsif node_type.eql?(:timer)
      transform_business_hours_id(data)
    else
      data[:actions].each do |value|
        value[:readers].map! { |reader| reader.transform_keys(&:to_s)} if value.key?(:readers)
      end
      list = data[:actions]
      execute_on = data[:target]&.to_sym
    end

    list.each do |item|
      transform_name(item, :rule_type, module_name, execute_on)
      transform_rhs_name(item, :rule_type, node_type, module_name)
      transform_node_values(item, node_type, module_name, args, execute_on)
      transform_lookup_data(item) if node_type.eql?(:action) && (item.dig(:lookup_data).present? || (item[:email_to].is_a?(Hash) && item.dig(:email_to, 'lookup_data').present?))
      transform_credential_id(item) if item[:name].eql?('trigger_webhook') && item.key?(:credential_id)

      if (Thread.current[:account_clone] && Thread.current[:clone_source_acc_id]) || Thread.current[:reverse_sync]
        source_account_id = Thread.current[:reverse_sync] ? Account.current.prod_account_id : Thread.current[:clone_source_acc_id]
        transform_sc_acc_id(item, source_account_id, Account.current.id)
      elsif Thread.current[:account_clone] && Thread.current[:clone_source_acc_id] && node_type.eql?(:reader) && item.dig(:parent_value).eql?('service_request_fields')
        item[:value] = replace_name_acc_id(item[:value], Thread.current[:clone_source_acc_id], Account.current.id)
      end
    end

    if node_type.eql?(:reader) && @import_mapper_info[BUSINESS_OBJECT_MODEL.to_sym].key?(data[:evaluate_on])
      data[:evaluate_on] = @import_mapper_info[BUSINESS_OBJECT_MODEL.to_sym][data[:evaluate_on]]
    end
    hash_data
  end

  def transform_event_name(item, type, module_name = nil)
    execute_on = (item[type].eql?("nested_rule") || item[type].eql?('nested_field')) ? :"#{module_name}_nested_field" : module_name
    item[:name] = module_name.eql?(:configitem) ? get_asset_type_field_name(item[:name]) : get_event_name(item[:name], execute_on)
    handle_event_nested_fields(item, module_name, execute_on) if item[type].eql?("nested_rule") || item[type].eql?('nested_field')
  end

  def get_event_name(name, execute_on = nil)
    return @field_ff_transform_mapper.dig(execute_on.to_sym, name) if execute_on.present? && @field_ff_transform_mapper.dig(execute_on.to_sym, name).present?
    return @field_transform_mapper[name] if @field_transform_mapper[name].present?
    name
  end

  def transform_name(item, type, module_name = nil, execute_on = nil)
    execute_on ||= item[:evaluate_on]
    item[:name] = module_name.eql?(:configitem) ? get_asset_type_field_name(item[:name]) : get_name(item[:name], execute_on)
    handle_nested_fields(item, module_name) if item[type].eql?("nested_rule")
  end

  def transform_rhs_name(item, type, node_type, module_name = nil)
    return unless node_type.eql?(:condition) || node_type.eql?(:action)
    item[:value] = module_name.eql?(:configitem) ? get_asset_type_field_name(item[:value]) : get_name(item[:value]) if item[:rhs_parent_value] || (item[:parent_value] && node_type.eql?(:action))
  end

  def transform_lookup_data(item, execute_on = nil)
    lookup_fields = item.key?(:lookup_data) ? item[:lookup_data] : item[:email_to]['lookup_data']
    transformed_value = if lookup_fields.is_a?(Array)
      if Account.current.sandbox_v3? && execute_on.present?
        lookup_fields.map { |field| (execute_on.present? && @field_ff_transform_mapper.dig(execute_on.to_sym, field).present?) ? @field_ff_transform_mapper.dig(execute_on.to_sym, field) : field }
      else
        lookup_fields.map { |field| @field_transform_mapper.key?(field) ? @field_transform_mapper[field] : field }
      end
    elsif execute_on.present? && @field_ff_transform_mapper.dig(execute_on.to_sym, lookup_fields)
      @field_ff_transform_mapper.dig(execute_on.to_sym, lookup_fields)
    elsif @field_transform_mapper.key?(lookup_fields)
      @field_transform_mapper[lookup_fields]
    else
      lookup_fields
                        end
    item.key?(:lookup_data) ? item[:lookup_data] = transformed_value : item[:email_to]['lookup_data'] = transformed_value
  end

  def transform_credential_id(cred_hash)
    credential_id = cred_hash.dig(:credential_id)
    transformed_name = Account.current.itil_credentials.find_by(id: credential_id)&.name if credential_id.present? && !credential_id.eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL)
    return if credential_id.nil? || credential_id.eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL)
    transformed_id = @import_mapper_info.dig(ITIL_CREDENTIAL_MODEL.to_sym, credential_id.to_i)
    cred_hash[:credential_display_name] = transformed_name if transformed_name.present?
    cred_hash[:credential_id] = transformed_id.to_s if transformed_id.present?
  end

  def transform_business_hours_id(timer_hash)
    bh_id = timer_hash.dig(:based_on, :type_id)
    return if bh_id.blank?
    transformed_id = @import_mapper_info[BUSINESSCALENDAR_MODEL.to_sym][bh_id.to_i] if @import_mapper_info[BUSINESSCALENDAR_MODEL.to_sym].present? && @import_mapper_info[BUSINESSCALENDAR_MODEL.to_sym][bh_id.to_i].present?
    timer_hash[:based_on][:type_id] = transformed_id if transformed_id.present?
  end

  def transform_sc_acc_id(item, from_acc_id, to_acc_id)
    if item.key?(:subconditions)
      item[:subconditions].each do |_key, val|
        val.each do |element|
          element[:name] = replace_name_acc_id(element[:name], from_acc_id, to_acc_id)
          element[:value] = get_name(element[:value]) if element[:rhs_parent_value].present?
          handle_sr_fields(element, from_acc_id, to_acc_id) if element[:sr_fields].present?
          if element.key?(:rule_type) && element[:rule_type].eql?('nested_rule') # handle sub conditions
            element[:nested_rules].each { |value| value[:name] = replace_name_acc_id(value[:name], from_acc_id, to_acc_id) }
          end
        end
      end
    elsif item[:email_to].present? && item[:email_to]['sr_lookup_fields'].present? || item.key?(:sr_lookup_fields)
      sr_lookup_fields = item.key?(:email_to) ? item[:email_to]['sr_lookup_fields'] : item[:sr_lookup_fields]
      sr_lookup_fields.each do |_key, val|
        if val.is_a?(Array)
          val.each do |element|
            change_sr_item_names(item, element, from_acc_id, to_acc_id)
          end
        elsif val.is_a?(Hash)
          change_sr_item_names(item, val, from_acc_id, to_acc_id)
        end
      end
      item[:sr_lookup_fields] = sr_lookup_fields if item.key?(:email_to)
    elsif item[:sr_fields].present?
      handle_sr_fields(item, from_acc_id, to_acc_id)
    end
    return unless (item[:email_to].is_a?(Hash) && item.dig(:email_to, 'lookup_data').present?) || item.dig(:lookup_data).present?
    lookup_fields = item.key?(:lookup_data) ? item[:lookup_data] : item[:email_to]['lookup_data']
    # assign agent lookup_data will be string
    transformed_value = lookup_fields.is_a?(Array) ? lookup_fields.map { |field| replace_name_acc_id(field, from_acc_id, to_acc_id) } : replace_name_acc_id(lookup_fields, from_acc_id, to_acc_id)
    item.key?(:lookup_data) ? item[:lookup_data] = transformed_value : item[:email_to]['lookup_data'] = transformed_value
  end

  def change_sr_item_names(item, element, from_acc_id, to_acc_id)
    old_value = element['value']
    element['value'] = replace_name_acc_id(element['value'], from_acc_id, to_acc_id)
    modify_in_value(item, element, old_value)
  end

  def change_modified_added_names(item, element)
    old_value = element['value']
    return unless @service_catalog_field_name_mapper && @service_catalog_field_name_mapper[old_value].present?
    element['value'] = @service_catalog_field_name_mapper[old_value]
    modify_in_value(item, element, old_value)
  end

  def modify_in_value(item, element, old_value)
    if item[:value].is_a?(Array)
      val_index = item[:value].index(old_value)
      item[:value][val_index] = element['value']
    elsif item[:value].eql?(old_value)
      item[:value] = element['value']
    end
  end

  def handle_sr_fields(item, from_acc_id, to_acc_id)
    item[:value] = replace_name_acc_id(item[:value], from_acc_id, to_acc_id)
    item[:sr_fields].each do |_key, element|
      element['value'] = replace_name_acc_id(element['value'], from_acc_id, to_acc_id)
    end
  end

  def replace_name_acc_id(name, from_acc_id, to_acc_id)
    from_acc_id = from_acc_id.to_s
    to_acc_id = to_acc_id.to_s
    data_split = name.split('_')
    data_split[-1] = to_acc_id if data_split[-1].eql?(from_acc_id)
    data_split.join('_')
  end

  def transform_event_values(item, module_name)
    mapper_info = @import_mapper_info
    name_attr = item[:name].to_sym
    name_attr_str = name_attr.to_s.split('_')[0..-2].join('_')
    name_attr = name_attr_str.to_sym if module_name == :configitem && %(product vendor domain).include?(name_attr_str)
    mapper_entity = (name_attr.eql?(:status) || (module_name == :configitem && name_attr_str.eql?('asset_state'))) ? WORKFLOW_STATUS_MAP[module_name] : WORKFLOW_COLUMN_MOD_MAP[name_attr]
    mapper_entity, mapper_info = lookup_field_mapper_cls(name_attr.to_s, module_name) if item[:field_type].eql?('custom_lookup')
    if mapper_entity
      transformed_from = mapper_info[mapper_entity][item[:from].to_i]
      transformed_to = mapper_info[mapper_entity][item[:to].to_i]
      item[:from] = transformed_from.to_s if transformed_from.present?
      item[:to] = transformed_to.to_s if transformed_to.present?
      if name_attr == :requested_item_added
      transformed_value = mapper_info[mapper_entity][item[:value].to_i]
      item[:value] = transformed_value.to_s if transformed_value.present?
      end
    end
  end

  def transform_node_values(item, node_type, module_name, args, execute_on = nil)
    transform_reader_node(item, args) and return if node_type.eql?(:reader)

    name_attr = item[:name].to_sym
    name_attr_str = name_attr.to_s.split('_')[0..-2].join('_')
    name_attr = name_attr_str.to_sym if module_name == :configitem && %(product vendor domain).include?(name_attr_str)
    mapper_entity = (name_attr.eql?(:status) || (module_name == :configitem && name_attr_str.eql?('asset_state'))) ? WORKFLOW_STATUS_MAP[module_name] : WORKFLOW_COLUMN_MOD_MAP[name_attr]

    if mapper_entity
      if node_type.eql?(:condition)
        value = item[:value]
        if value.is_a?(Array)
          item[:value] = value.map! {|val| @import_mapper_info[mapper_entity][val.to_i].present? ? @import_mapper_info[mapper_entity][val.to_i].to_s : val}
        else
          val = (value.to_i != 0) ? value.to_i : value
          transformed_value = @import_mapper_info[mapper_entity][val]
          item[:value] = transformed_value.to_s if transformed_value.present?
        end
        item[:subconditions] = handle_sub_conditions(item[:subconditions]) if item[:subconditions].present?
      else
        col_name = item.key?(:email_to) ? :email_to : :value
        value = item[col_name]
        if item.key?(:sr_lookup_fields) && item[:sr_lookup_fields].present?
          item[:sr_lookup_fields] = item[:sr_lookup_fields].transform_keys do |key|
            transform_catalog_id(key)
          end
          item[:sr_lookup_fields].each do |_key, val|
            if val.is_a?(Array)
              val.each do |element|
                element.stringify_keys!
                change_modified_added_names(item, element)
              end
            else
              val.stringify_keys!
              change_modified_added_names(item, val)
            end
          end
        end
        if value.is_a?(Array)
          item[col_name] = transform_val_array(mapper_entity, value.split(",").flatten)
        elsif value.is_a?(Hash)
          new_value = {}
          if name_attr == :send_email_to
            user_val = item[col_name][:user]
            cab_val = item[col_name][:cab] if(module_name == :change)
            req_group_val = item[col_name][:rg_list]
            new_value["cab"] = transform_val_array(:Group, cab_val) if(module_name == :change)
            new_value["user"] = transform_val_array(mapper_entity,user_val)
            new_value["rg_list"] = transform_val_array(REQ_GROUP_MODEL.to_sym, req_group_val)
            if item[col_name][:sr_lookup_fields].present?
              new_value['sr_lookup_fields'] = item[col_name][:sr_lookup_fields].transform_keys do |key|
                transform_catalog_id(key)
              end
              new_value['sr_lookup_fields'].each do |_key, val|
                val.each do |element|
                  element.stringify_keys!
                  change_modified_added_names(new_value, element)
                end
              end
            end
            new_value['lookup_data'] = item[col_name][:lookup_data]
          elsif name_attr == :send_approval_mail && module_name == :change && (item[col_name].keys&.map(&:to_s) & WF_CHANGE_APPROVAL_LIST).present?
            WF_CHANGE_APPROVAL_LIST.each do |key|
              value = item.dig(col_name, key.to_sym)
              next unless value.present?
              transformer_val = key.to_s.eql?('cab_data') ? :Group : mapper_entity
              new_value[key.to_s] = value.is_a?(Array) ? transform_val_array(transformer_val, value) : transform_single_value(transformer_val, value)
            end
          else
            value.each do |key, val|
              key_val = key.to_s.to_i
              key_val = @import_mapper_info[:Group][key_val] if @import_mapper_info[:Group][key_val].present?
              new_value[key_val.to_s] = val.is_a?(Array) ? transform_val_array(mapper_entity, val) : transform_single_value(mapper_entity, val)
            end
          end
          item[col_name] = new_value
        elsif item[col_name].present? && value.present?
          item[col_name] = transform_single_value(mapper_entity, value)
        end
      end
    elsif item[:field_type].eql?("custom_multi_select_dropdown") || item[:field_type].eql?('custom_multi_lookup')
      if node_type.eql?(:action)
        name = item[:name]
        name_split = name.split("___")
        is_delta_action = name_split.count > 1
        if is_delta_action
          execute_on ||= item[:evaluate_on]
          prefix = name_split.first
          col_name = name_split.last
          if execute_on.present? && @field_ff_transform_mapper.dig(execute_on.to_sym, col_name).present?
            col_name = @field_ff_transform_mapper.dig(execute_on.to_sym, col_name)
          elsif @field_transform_mapper[col_name].present?
            col_name = @field_transform_mapper[col_name]
          end
          item[:name] = "#{prefix}___#{col_name}"
        end
      end
      transform_lookup_values(item, execute_on || module_name) && return if item[:field_type].eql?('custom_multi_lookup')
      mapper = @pl_display_id_mapper[HELPDESK_PL_MODEL.to_sym]
      value = item[:value]
      if value.is_a?(Array)
        item[:value] = value.map! { |val| mapper[val.to_i].present? ? mapper[val.to_i].to_s : val }
      else
        item[:value] = mapper[value.to_i].present? ? mapper[value.to_i].to_s : value
      end
    elsif item[:field_type].eql?('custom_lookup')
      transform_lookup_values(item, execute_on || module_name)
    elsif item.key?(:sr_fields)
      transform_sr_fields(item)
    end
  end

  def transform_reader_node(item, args)
    if item.key?(:parent_value)
      item[:value] = get_name(item[:value])
      handle_reader_nested_fields(item) if item.key?(:nested_rules)
    elsif item.key?(:lookup_type)
      mod = LOOKUP_MOD_BY_READER_NAME[item[:lookup_type]].to_sym
      item[:value] = @import_mapper_info[mod][item[:value].to_i].to_s if @import_mapper_info[mod].key?(item[:value].to_i)
    else
      bo_record_mod_mapper = args[:evaluate_on].in?(STANDARD_CUSTOM_OBJECT) ? fetch_std_obj_map(args[:evaluate_on]) : fetch_record_mod_map(args[:evaluate_on].to_i)
      pick_list_mod = bo_record_mod_mapper[item[:name].to_sym].to_sym if bo_record_mod_mapper&.key?(item[:name].to_sym)
      if pick_list_mod.present? && @pl_display_id_mapper[pick_list_mod.to_sym].key?(item[:value].to_i)
        item[:value] = @pl_display_id_mapper[pick_list_mod.to_sym][item[:value].to_i].to_s
      end
    end
  end

  def transform_val_array(mapper, value, mapper_info = nil)
    mapper_info ||= @import_mapper_info
    value.map { |val| transform_single_value(mapper, val, mapper_info) }
  end

  def transform_single_value(mapper, value, mapper_info = nil)
    mapper_info ||= @import_mapper_info
    transformed_value = mapper_info[mapper][value.to_i]
    transformed_value.present? ? transformed_value.to_s : value
  end

  def handle_sub_conditions(conditions)
    transformed_condition = {}
    conditions.each do |id, data|
      prod_value = @import_mapper_info[CATALOG_ITEM_MODEL.to_sym][id.to_s.to_i]
      prod_value = id unless prod_value.present?
      data.each do |sc_hash|
        if sc_hash[:data_source].present? && LOOKUP_FIELD_MAP.key?(sc_hash[:data_source].to_sym)
          _module = LOOKUP_FIELD_MAP[sc_hash[:data_source].to_sym]
          resolved_values = []
          sc_hash[:value].each do |val|
            tran_value = @import_mapper_info[_module.to_sym][val.to_i]
            val = tran_value.present? ? tran_value.to_s : val
            resolved_values << val
          end
          sc_hash[:value] = resolved_values
        elsif sc_hash.key?(:sr_fields)
          transform_sr_fields(sc_hash)
        end
      end
      transformed_condition[prod_value.to_s] = data
    end
    transformed_condition
  end

  def get_name(name, execute_on = nil, reader_data = false)
    return @field_ff_transform_mapper.dig(execute_on.to_sym, name) if execute_on.present? && @field_ff_transform_mapper.dig(execute_on.to_sym, name).present?
    return @field_transform_mapper[name] if @field_transform_mapper[name].present?
    acc = Account.current
    data_split = name.split("_")
    last_comp =  data_split.last
    return data_split[0..-2].push(acc.id).join("_") if reader_data && acc.is_prod? && last_comp.eql?(acc.sandbox_account_id.to_s)
    return name unless last_comp == acc.prod_account_id.to_s || last_comp == acc.id.to_s
    if Thread.current[:sandbox_pk_transform]
      name = data_split[0..-2].push(acc.id).join("_") if acc.is_sandbox? && last_comp == acc.prod_account_id.to_s
    else
      name = account_id_changed_name(acc, data_split) if replace_account_id?(acc, last_comp)
    end
    name
  end

  def get_asset_type_field_name(name, is_nested_rule = false)
    data_split = name.split('_')
    last_comp =  data_split.last
    model_name = is_nested_rule ? CMDB_CI_TYPE_FIELD_MODEL.to_sym : CMDB_CI_TYPE_MODEL.to_sym
    name = data_split[0..-2].push(@import_mapper_info[model_name][last_comp.to_i]).join('_') if last_comp.integer? && @import_mapper_info.dig(model_name, last_comp.to_i).present?
    name
  end

  def transform_catalog_id(key)
    mapper_value = @import_mapper_info[CATALOG_ITEM_MODEL.to_sym][key.to_s.to_i]
    mapper_value.present? ? "#{mapper_value}" : "#{key}"
  end

  def handle_asset_event_nested_fields(item)
    item[:from_nested_rules].each { |nest| nest[:name] = get_asset_type_field_name(nest[:name], true) }
    item[:to_nested_rules].each { |nest| nest[:name] = get_asset_type_field_name(nest[:name], true) }
    item[:nested_rule].each { |nest| nest[:name] = get_asset_type_field_name(nest[:name], true) }
  end

  def handle_event_nested_fields(item, module_name, execute_on = nil)
    [:nested_rule, :from_nested_rules, :to_nested_rules].each do |nested_key|
      item[nested_key].each do |nest|
        nest[:name] = module_name.eql?(:configitem) ? get_asset_type_field_name(nest[:name], true) : get_name(nest[:name], execute_on)
      end
    end
    item[:category_name] = module_name.eql?(:configitem) ? get_asset_type_field_name(item[:category_name]) : get_name(item[:category_name], execute_on) if item[:category_name]
  end

  def handle_nested_fields(item, module_name)
    item[:nested_rules].each do |nest|
      nest[:name] = module_name.eql?(:configitem) ? get_asset_type_field_name(nest[:name], true) : get_name(nest[:name])
    end
    item[:category_name] = module_name.eql?(:configitem) ? get_asset_type_field_name(item[:category_name]) : get_name(item[:category_name]) if item[:category_name]
  end

  def handle_reader_nested_fields(item)
    item[:nested_rules].each do |nest|
      nest[:name] = get_name(nest[:name], nil, true)
      nest[:column_name] = get_name(nest[:column_name], nil, true) if nest[:column_name].present?
    end
  end

  def transform_position(hash_data)
    position_list = wf_position_list(hash_data)
    max_position = position_list.max
    wf_position = hash_data[:position]
    if position_list.include?(wf_position)
      hash_data[:position] = max_position + 1
    end
  end

  def wf_position_list(hash_data)
    if Workspace.multi_workspace_mode?
      Account.current.workflows.where(module_id: hash_data[:module_id], workspace_id: Workspace.current.display_id).pluck(:position).compact
    else
      Account.current.workflows.where(module_id: hash_data[:module_id]).pluck(:position).compact
    end
  end

  def generate_parent_id_mapping(workflow_data)
    data = workflow_data[OPERATION_ADDED]
    return workflow_data unless data.present?
    parent_id_map = {}
    discard_workflow = []
    conflict_data = workflow_data[OPERATION_CONFLICT]
    existing_conflict_case = conflict_data.keys unless conflict_data.nil?
    existing_conflict_case ||= []
    data.each do |key,value|
      id = get_parent_id_from_file(key.to_s)
      parent_id = value[:parent_id]
      parent_id_map[id] = (parent_id_map.key?(parent_id) ? parent_id_map[parent_id] : parent_id)
      next if Account.current.v2_prod? && value[:status].eql?(Workflow::STATES[:draft]) && parent_id.present?
      if value[:status].eql?(Workflow::STATES[:archive])
        discard_workflow << id
        data.delete(key)
        next
      else
        value[:parent_id] = parent_id_map[id] if parent_id_map.key?(id)
      end
      parent_id = parent_id_map[parent_id] unless parent_id_map[parent_id].nil?
      conflict_id = "#{parent_id}.txt"
      if !parent_id.nil? && conflict_id.in?(existing_conflict_case)
        data_value = data.delete(key)
        data_value[:parent_id] = parent_id_map[parent_id] if parent_id_map[parent_id].present? && Account.current.v2_prod?
        valid_sync_error = ((!Account.current.v2_prod?) ? true : (value[:parent_id].in?(@non_archieve_workflow) ? false : true))
        workflow_data[OPERATION_SYNC_ERROR][key] = {sync_error: I18n.t('js_translations.sandbox.workflow/wf_base.sync_error'), valid_sync_error: valid_sync_error, data: {WORKFLOW_MODEL.underscore => data_value}}
        conflict_data.delete(conflict_id)
        discard_workflow << id
        discard_workflow << parent_id unless parent_id.nil?
      end
    end
    return parent_id_map,discard_workflow
  end

  def active_workflow_ids
    prod_active_workflow_ids = []
    current_account = Account.current
    is_prod = current_account.is_prod?
    if is_prod
        prod_active_workflow_ids = current_account.workflows.where("status in (?) or (status = ? && parent_id IS NOT NULL)", [Workflow::STATES[:active], Workflow::STATES[:inactive]], Workflow::STATES[:draft]).ids
    else
        Sharding.select_shard_of(current_account.prod_account_id) do
          pr_account = Account.fetch_by_id(current_account.prod_account_id).make_current
          ActsAsTenant.current_tenant = pr_account
          prod_active_workflow_ids = pr_account.workflows.where("status in (?) or (status = ? && parent_id IS NOT NULL)", [Workflow::STATES[:active], Workflow::STATES[:inactive]], Workflow::STATES[:draft]).ids
        end
    end
    current_account.make_current
    ActsAsTenant.current_tenant = current_account
    prod_active_workflow_ids
  end

  def handle_conflict_data(workflow_data, parent_id_map, discard_workflow)
    data = workflow_data[OPERATION_ADDED]
    workflow_data[OPERATION_SYNC_ERROR] ||= {}
    discard_workflow ||= []
    workflow_data, discard_workflow = handle_draft_case_v2(workflow_data, discard_workflow) if Account.current.v2_prod?
    conflict_map = parent_id_map.select {|k,v| v.in?(discard_workflow)}
    conflict_map.each do |k,v|
      added_id = "#{k}.txt".freeze
      data.delete(added_id) if data.key?(added_id)
      discard_workflow << k
    end
    workflow_data.delete(OPERATION_ADDED) if workflow_data[OPERATION_ADDED] && workflow_data[OPERATION_ADDED].keys.blank?
    identify_name_changed_conflict(workflow_data)
    workflow_data.delete(OPERATION_CONFLICT) if OPERATION_CONFLICT.in?(workflow_data.keys) && workflow_data[OPERATION_CONFLICT].keys.blank?
    return discard_workflow
  end

  def handle_draft_case_v2(workflow_data, discard_workflow)
    workflow_data[OPERATION_CONFLICT].each do |k, v|
      record_id = get_id_from_file(k)
      next unless draft_sync_error(v, record_id) || draft_update_invalid(v, record_id)
      discard_workflow << k
      workflow_data[OPERATION_CONFLICT].delete(k)
      workflow_data[OPERATION_SYNC_ERROR][k] = {sync_error: I18n.t('js_translations.sandbox.workflow/wf_base.sync_error'), valid_sync_error: false, data: {'workflow/wf_base' => v}}
      if draft_update_invalid(v, record_id)
        workflow_data[OPERATION_SYNC_ERROR][k][:valid_sync_error] = true
        workflow_data[OPERATION_SYNC_ERROR][k][:invalid_update] = true
        @config_updated_wfs << record_id
      end
    end
    return workflow_data, discard_workflow
  end

  def identify_name_changed_conflict(workflow_data)
    conflict_data = workflow_data[OPERATION_CONFLICT] || {}
    conflict_data.each do |k,v|
      flag = false
      id = get_parent_id_from_file(k.to_s)
      if (:name).in?(v.keys)
        account = Account.current
        workflow = account.all_workflows.where(id: id).last
        flag = true unless workflow.present?
        other_account_id  = account.is_prod?  ? account.sandbox_account_id : account.prod_account_id
        Sharding.select_shard_of(other_account_id) do
          other_account = Account.fetch_by_id(other_account_id).make_current
          ActsAsTenant.current_tenant = Account.current
          workflow = other_account.all_workflows.where(id: id).last
          flag ||= true unless workflow.present?
        end unless flag
        account.make_current
        ActsAsTenant.current_tenant = Account.current
        if flag
          if v[:status] == Workflow::STATES[:active]
            workflow_data[OPERATION_SYNC_ERROR][k] = {sync_error: I18n.t('js_translations.sandbox.workflow/wf_base.sync_error'), valid_sync_error: true, data: {WORKFLOW_MODEL.underscore => conflict_data.delete(k)}}
          else
            conflict_data.delete(k)
          end
        end
      end
    end
    workflow_data
  end

  def delete_dependent_module_data(diff_hash,discard_workflow)
    mod_dependency =[WORKFLOW_EVENT_MODEL, WORKFLOW_NODE_MODEL]
    deleted_event_list = []
    mod_dependency.each do |mod|
      diff_hash[mod.underscore].each do |operation,data|
        data.each do |key,value|
          parent_file_id = get_parent_id_from_file(key.to_s)
          file_id = get_id_from_file(key.to_s)
          if "#{parent_file_id}.txt".in?(diff_hash[WORKFLOW_MODEL.underscore][OPERATION_SYNC_ERROR].keys)
            next if Account.current.v2_prod? && parent_file_id.in?(@non_archieve_workflow) && !parent_file_id.in?(@config_updated_wfs)
            diff_hash[WORKFLOW_MODEL.underscore][OPERATION_SYNC_ERROR]["#{parent_file_id}.txt"][:data][mod.underscore] ||= []
            diff_hash[WORKFLOW_MODEL.underscore][OPERATION_SYNC_ERROR]["#{parent_file_id}.txt"][:data][mod.underscore] << data.delete(key)
          elsif parent_file_id.in?(discard_workflow)
            data.delete(key)
          end
        end
        diff_hash[mod.underscore].delete(operation) if diff_hash[mod.underscore][operation].keys.blank?
      end
      diff_hash.delete(mod.underscore) if diff_hash[mod.underscore] && diff_hash[mod.underscore].keys.blank?
    end
    diff_hash
  end

  def transform_lookup_values(item, execute_on = nil)
    item_name = (item[:name].split('___')[0].eql?('append') || item[:name].split('___')[0].eql?('remove')) ? item[:name].split('___')[1].to_s : item[:name].to_s
    mapper_cls, mapper_info = lookup_field_mapper_cls(item_name, execute_on)
    return if mapper_cls.blank?
    if item[:value].is_a?(Array)
      item[:value] = transform_val_array(mapper_cls, item[:value], mapper_info)
    else
      item[:value] = transform_single_value(mapper_cls, item[:value], mapper_info)
    end
  end

  def map_deleted_nodes_to_parent(diff_hash)
    mod_dependency = [WORKFLOW_EVENT_MODEL, WORKFLOW_NODE_MODEL]
    mod_dependency.each do |mod|
      diff_hash[mod.underscore].each do |operation, data|
        next unless operation.eql?(OPERATION_DELETED)
        data.each do |key, value|
          parent_file_id = get_parent_id_from_file(key.to_s)
          @deleted_nodes[parent_file_id] ||= []
          @deleted_nodes[parent_file_id] << value[:wf_node]
        end
      end
    end
  end

  def lookup_field_mapper_cls(field_name, execute_on = nil)
    field_assoc = MOD_VS_FIELD_ASSOC[execute_on]
    module_name = execute_on.to_s
    lookup_field = Account.current.safe_send(field_assoc).detect { |field| field.all_lookup_field? && (field.prefered_ff_col == field_name || field.name == field_name) }
    if Account.current.custom_lookup_supported_for?(module_name) && lookup_field.bo_lookup?
      mapper_class = lookup_field.bo_id
      mapper_info = @bo_record_display_id_mapper
    else
      mapper_class = LookupFields::Constants::DATA_SOURCE_CLASSES[lookup_field.data_source]&.to_sym
      mapper_info = @import_mapper_info
    end
    [mapper_class, mapper_info]
  end

  def transform_sr_fields(item)
    item[:sr_fields] = item[:sr_fields].transform_keys(&:to_s)
  end

  def draft_sync_error(draft_value, record_id = nil)
    (Account.current.v2_prod?) && draft_value.key?(:status) && record_id.in?(@non_archieve_workflow) && draft_value[:status][0] == Workflow::STATES[:draft] && (draft_value[:status][1] == Workflow::STATES[:active] || draft_value[:status][1] == Workflow::STATES[:inactive])
  end

  def draft_update_invalid(draft_value, record_id = nil)
    return false unless draft_value.key?(:additional_config)
    sb_keys = draft_value[:additional_config][1].keys
    sb_keys = sb_keys + @deleted_nodes[record_id] if @deleted_nodes[record_id].present?
    (draft_value[:additional_config][0].keys - sb_keys).present?
  end

  def replace_account_id?(account, field_account_id)
    account.is_sandbox? && field_account_id == account.id.to_s
  end

  def account_id_changed_name(account, field_name_parts)
    field_name_parts[0..-2].push(account.prod_account_id).join('_')
  end
end
