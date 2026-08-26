# frozen_string_literal: true
module Workflow::FunctionalNodesUtil
  include Workflow::FunctionalDataUtil
  FIELD_TYPE = [:custom_dropdown , :default_category, :nested_rule, :custom_text, :custom_paragraph]
  STD_CUSTOM_OBJECT_FIELDS = %w(asset_tag display_id name description)
  NESTED_FIELD_TYPE = [:nested_field, :default_category]
  NODE_PREFIX = {
    reader: 'R',
    orchestration: 'A',
    parser: 'P',
    webrequest: 'W',
    expression: 'E',
    subflow: 'S',
    loop_block: 'L'
  }
  DEFAULT_FEILDS = [:status, :priority, :impact, :urgency, :source, :risk, :ticket_type, :change_type, :realease_type, :problem_type]
  NON_FIELD_TYPE_NODES = %w(orchestration parser webrequest reader expression subflow input output)
  PARENT_TYPE_READER = 'reader'
  PARENT_TYPE_SUBFLOW = %w(input output subflow)
  DYNAMIC_PLACEHOLDER_FIELDS = %w(custom_paragraph custom_text custom_number placeholder_text)
  TEXT_FIELDS_LIMIT = {'custom_paragraph' => 65535, 'custom_text' => 255, 'TEXT' => 255, 'placeholder_text' => 255}
  DEFAULT_DATE_FIELDS = %w(update_ticket_due_by due_by planned_start_date planned_end_date)

  def node_label_id (label_id, type)
    "#{NODE_PREFIX[type]}#{label_id}"
  end

  # rubocop:disable all
  def decode_node(node, evaluate_on = nil)
    if %w(set_requester set_request_for).include?(node[:name])
      node[:readers].present? || (return node, false)
      r = node[:readers].first.symbolize_keys
      r[:parent_value] = r[:node_id]
      r, status = functional_node_value(r, evaluate_on)
      node[:value] = r[:value]
      return node, status
    end
    # skip action in case lego record is empty
    skip_action = false
    handle_email_add_note(node, evaluate_on)
    if node.key?(:parent_value)
      if node.key?(:parent_type)
        field_type = (NON_FIELD_TYPE_NODES.include?(node[:parent_type]) && node[:parent_type] != PARENT_TYPE_READER && !PARENT_TYPE_SUBFLOW.include?(node[:parent_type])) ? nil : node[:field_type]&.to_sym
        node, skip_action = functional_node_value(node, evaluate_on, field_type)
      else
        # Log missing parent_type on expression used in reader nodes.
        # Todo: Remove the log after rootcause identification.
        if node[:value] == 'result'
          Rails.logger.info("#Decode Node - expression without parent type for acc #{Account.current.id}")
          return node, false
        end
        evaluate_on = custom_eval(evaluate_on, node)
        if node.key?(:field_type)
          # this is required in case ticket_field.<custom_drop_down_field> or ticket_field.<dependent_dd>
          node = display_id(evaluate_on, node)
        elsif node[:parent_value].eql?('system') && node[:value].eql?('current_date')
          node[:value] = Time.zone.now.beginning_of_day
        elsif node[:parent_value].eql?('requester')
          begin
            node[:value] = evaluate_on.requester.safe_send(node[:value])
          rescue => e
            raise_user_field_error(node[:value], e)
          end
        elsif node[:parent_value].eql?('requested_for')
          begin
            node[:value] = evaluate_on.requested_for_user.safe_send(node[:value])
          rescue => e
            raise_user_field_error(node[:value], e)
          end
        else
          if evaluate_on.is_a?(Itil::ItTask) && !node[:parent_value].in?(%w(task task_fields))
            node[:value] = get_value(evaluate_on.taskable, node[:value])
          else
            node[:value] = get_value(evaluate_on, node[:value])
          end
        end
      end
    elsif DYNAMIC_PLACEHOLDER_FIELDS.include?(node[:field_type])
      resolve_placeholder(evaluate_on, node)
    elsif node.key?(:sr_fields) # This handling can be removed after 6 months
      node[:value] = resolve_sr_fields(node, evaluate_on)
    end
    skip_action = handle_date_field(node, evaluate_on) if node.key?(:date_field)
    skip_action = handle_status_field(node, evaluate_on) if evaluate_on.is_a?(Itil::ItTask) && node[:name].eql?('status')
    return node, skip_action
  end
  # rubocop:enable all

  private

  def handle_date_field(node, evaluate_on)
    node[:value] = parse_time_value(node[:value])
    node[:value] = (node[:value].present? && node[:date_only].eql?('true')) ? (node[:sr_fields].blank? ? node[:value].to_date : node[:value].to_datetime.utc.to_date) : node[:value]
    return false unless DEFAULT_DATE_FIELDS.include?(node[:name])
    return true if node[:value].nil?
    false
  end

  def handle_status_field(node, evaluate_on)
    taskable_mod = evaluate_on.taskable_type.demodulize.downcase
    !Task::Status.fetch_active_status_ids(taskable_mod).include?(node[:value].to_i)
  end

  def resolve_sr_fields(node, evaluate_on)
    sr_cus_field = node[:sr_fields]
    item_id, field = sr_cus_field.first
    req_item = evaluate_on.requested_catalog_items.includes(:item).find_by(item_id: item_id)
    value_hash = req_item.present? ? req_item.custom_fields_hash(strip_id: false) : {}
    value_hash[field['value']]
  end

  def parse_time_value(value)
    return if value.blank?
    return value if value.is_a?(Time) || value.is_a?(Date)
    Time.zone.parse(value) rescue nil
  end

  def functional_node_value(node, evaluate_on, column_type = nil)
    skip_action = true
    reader_wf_node = node[:parent_value].to_s
    column_name = node[:value]
    data = retrieve_node_context(evaluate_on)
    node_value = data[reader_wf_node] if data.present?
    if node_value.present?
      if node[:nested_rules].present? && column_type.in?(NESTED_FIELD_TYPE)
        return handle_subflow_nested_field(node, node_value, column_name) if PARENT_TYPE_SUBFLOW.include?(node[:parent_type])
        return handle_nested_field(node, node_value, column_name)
      end
      if !PARENT_TYPE_SUBFLOW.include?(node[:parent_type]) && ((!column_name.in?(STD_CUSTOM_OBJECT_FIELDS) && column_type && column_type.in?(FIELD_TYPE)) || node[:name] == 'ticket_type')
        value = node_value["#{column_name}_value"]
      elsif node.key?(:parent_type) && node[:parent_type].eql?('parser')
        paths = column_name.split('.')
        value = node_value.resolve_path(paths) if node_value.is_a?(JsonDrop)
      elsif node[:parent].eql?('loop_data')
        current_itr = evaluate_on.instance_variable_get(:@current_iteration).to_s
        value = node_value[current_itr].safe_send(node[:value])
      else
        value = node_value.dig(*column_name.split('.'))
        data_type = node_value["#{column_name}_data_source_type"] if node_value["#{column_name}_data_source_type"] == Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:cab]
        node[:data_source_type] = data_type if data_type.present?
      end
      # This is used to resolve the id value for subflow, input, output objects
      if %w(subflow input output).include?(node[:parent_type]) || reader_wf_node.to_i == Workflow::SubflowDef::TYPES[:subflow] || reader_wf_node.to_i.in?(Workflow::WORKFLOW_CONSTANTS[:subflow])
        value = value.is_a?(Hash) ? (value.dig("id") || value.dig("bo_display_id")) : value
      end
      skip_action = ((node.dig(:name)&.to_sym.in?(DEFAULT_FEILDS) && value.blank?) ? true : false)
    end
    node[:value] = value
    return node, skip_action
  end

  def custom_field_name(field_name)
    "#{field_name}_value".to_sym
  end

  def label_prefix(node_type)
    case node_type
    when :reader
      return 'R'
    end
  end

  def handle_nested_field(node, node_value, column_name)
    nested_columns = node_value[column_name]['nested_fields'] if node_value[column_name].present?
    skip_action = nested_columns.present? ? false : true
    level = 0
    nested_columns.each do |f_name, value|
      next if f_name == "#{column_name}_value"
      value ||= ''
      if level == 0
        node[:value] = value
      elsif node[:nested_rules][level - 1].present?
        node[:nested_rules][level - 1][:value] = value
      end
      level += 1
    end
    return node, skip_action
  end

  def handle_subflow_nested_field(node, node_value, column_name)
    keys = column_name.split(".")
    parent_val = node_value.dig(*keys)
    node[:value] = parent_val
    if node[:nested_rules].is_a?(Array)
      node[:nested_rules].each do |rule|
        name = rule[:name]
        rule[:value] = node_value[keys.first][name] if node_value[keys.first].present? && node_value[keys.first].key?(name)
      end
    end
    return node, false
  end

  def handle_email_add_note(node, evaluate_on)
    return handle_send_approval_mail_v2(node, evaluate_on) if node[:name] == 'send_approval_mail' && (node.dig(:meta, :readers).present? || node.dig(:meta, :loop_data).present?)
    return node unless node.key?(:readers)
    action_name = node[:name].to_sym
    node[:readers].each do |reader_hash|
      reader_hash[:parent_value] = reader_hash['node_id']
      update_hash, _skip_action = functional_node_value(reader_hash.symbolize_keys, evaluate_on)
      present_id = (action_name == :send_approval_mail) ? reader_hash['value'] : reader_hash['id']
      if action_name == :send_email_to
        node[:value] = reader_hash['value']
        node[:field_name] = reader_hash['fieldName'] || :email_to
      end
      case action_name
      when :add_watcher, :add_a_cc
        handle_add_watcher(node, update_hash[:value], reader_hash)
      when :send_approval_mail, :send_email_to
        safe_send(:"handle_#{action_name}", node, update_hash[:value], present_id, reader_hash['type'], update_hash[:data_source_type])
      else
        # for actions handle_add_note, handle_send_email_to_agent, handle_send_email_to_group,handle_send_email_to_agent
        safe_send(:"handle_#{action_name}", node, update_hash[:value], present_id, reader_hash['type'])
      end
    end
    node
  end

  def handle_send_approval_mail_v2(node, evaluate_on)
    resolve_approval_meta(node, evaluate_on, :readers)
    resolve_approval_meta(node, evaluate_on, :loop_data) if Account.current.er_wf_loop_node?
    node['V1'] = handle_email_add_note(node['V1'], evaluate_on) if node.key?('V1')
    node
  end

  def resolve_approval_meta(node, evaluate_on, group_type)
    items = node[:value].select { |val| val[:type] == group_type.to_s }.uniq
    return if items.blank?
    items.each do |item|
      key1, key2 = item[:value].split('.', 2).map(&:to_sym)
      meta_entry = node[:meta][group_type][key1][key2]
      meta_entry[:parent_value] = meta_entry[:node_id]
      result, _skip_action = functional_node_value(meta_entry, evaluate_on)
      result[:value] = format_cab_value(true, result[:value], result[:data_source_type])
      node[:meta][group_type][key1][key2] = result
    end
  end

  def handle_add_watcher(node, id, reader_hash)
    node[:value] = Array.wrap(node[:value])
    indx = node[:value].find_index(reader_hash['value'])
    node[:value][indx] = id
  end
  alias_method :handle_add_a_cc, :handle_add_watcher

  def handle_send_email_to(node, id, present_id, type = nil, data_type = false)
    email_key = node.delete(:field_name).to_sym
    node.dig(email_key, 'user').delete(present_id)
    key = 'user'
    if type.present? && type == 'group'
      key = 'ag_list'
    elsif cab?(data_type)
      key = 'cab'
    end
    node[email_key][key] ||= []
    node[email_key][key] << id.to_i unless id.nil?
    node
  end

  def handle_add_note(node, id, present_id, type = nil)
    key = :"value_#{node[:identity]}"
    node[key].delete(present_id) if node[key].kind_of?(Array)
    user = Account.current.users.select(:name, :email, :string_uc02).find_by(id: id)
    return node unless user.present?
    alter_to_value(node, key, "#{user.name} <#{user.email}>")
    node
  end

  def handle_send_approval_mail(node, id, present_id, type = nil, data_type = false)
    if node[:value].kind_of?(Hash) && node[:value].key?('reader_data')
      node[:value]['reader_data'].delete(present_id) if node[:value]['reader_data'].kind_of?(Array)
      id = format_cab_value(true, id, data_type)
      alter_to_value(node[:value], 'reader_data', id)
      node[:value]['reader_data'].flatten! if node[:value]['reader_data'].kind_of?(Array)
    else
      node[:value].delete(present_id) if node[:value].kind_of?(Array)
      id = format_cab_value(false, id, data_type)
      alter_to_value(node, :value, id)
    end
    node
  end

  def handle_send_email_to_agent(node, id, present_id, type = nil)
    alter_to_value(node, :email_to, id)
    node
  end
  alias_method :handle_send_email_to_group, :handle_send_email_to_agent

  def alter_to_value(node, key, id)
    if node[key].kind_of?(Array)
      node[key] << id
    else
      node[key] = id
    end
    node
  end

  def handle_wf_osr(node, evaluate_on)
    return node unless node.key?(:osr_config) && node[:osr_config]&.key?('parentID')
    reader_hash = node[:osr_config]
    reader_hash[:parent_value] = reader_hash['node_id']
    update_hash, _skip_action = functional_node_value(reader_hash.symbolize_keys, evaluate_on)
    update_hash[:value]
  end

  # Cab value needs to be returned as a hash of agent ids i.e. <i> { cab_id => [agent_ids] } </i>, for send approval email actions.
  def format_cab_value(is_change_ms, value, data_type)
    return value unless cab?(data_type) && value.present?
    cab_agents = Account.current.agent_groups.where(group_id: value).pluck(:user_id)
    return cab_agents if is_change_ms
    return {value => cab_agents}
  end

  # check if the field is of type cab lookup
  def cab?(data_type)
    return true if data_type == Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:cab]
    false
  end

  def resolve_placeholder(evaluate_on, node)
    if node[:evaluate_type]&.eql?('assets') && node[:name].eql?('display_id')
      node[:value] = resolved_node_data(evaluate_on, node[:value])
    else
      case node[:field_type]
      when 'custom_text', 'custom_paragraph', 'TEXT', 'placeholder_text'
        node[:value] = resolved_node_data(evaluate_on, node[:value]).truncate(TEXT_FIELDS_LIMIT[node[:field_type]])
      when 'custom_number', 'NUMBER'
        node[:value] = resolved_node_data(evaluate_on, node[:value]).to_i
      end
    end
  end

  def next_event_id(workflow)
    next_event(workflow).try(:id)
  end

  def next_event(workflow)
    next_node = next_node(@current_node)
    return nil unless next_node
    workflow.events.find_by(wf_node: next_node)
  end

  def raise_user_field_error(field_value, error)
    unless error.is_a?(NoMethodError) && field_value.to_s.start_with?('cf_') &&
           error.message.include?('undefined method')
      raise Workflow::Exceptions::Common::UnexpectedError.new("Unexpected Error: #{error.message}, and class: #{error.class}")
    end

    error_message = "Customer misconfiguration Error: Custom field '#{field_value}' not found. #{error.message}"
    Rails.logger.info(error_message)
    raise Workflow::Exceptions::Common::InvalidConfiguration.new(error_message)
  end
end
