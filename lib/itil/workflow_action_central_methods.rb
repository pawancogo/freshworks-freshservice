# frozen_string_literal: true
module Itil::WorkflowActionCentralMethods # rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
  include Itil::WorkflowNodeCentralMethods
  WF_CHANGE_APPROVAL_KEYS = [:user_data, :cab_agents, :cab_data, :reader_data].freeze
  READER_AUDIT_PLACEHOLDER_KEYS = %i[value rg_list ag_list external_emails email_to].freeze
  SEND_EMAIL_TO_BUCKET_FIELD_KEYS = %i[user rg_list ag_list cab sr_lookup_fields lookup_data external_emails].freeze
  TICKET_MODULE_TYPE = :ticket
  CHANGE_MODULE_TYPE = :change

  # rubocop:disable all
  def build_action_changes(node_changes)
    changes = {}
    old_target = node_changes.dig(0, :target)
    new_target = node_changes.dig(1, :target)
    changes[:target_type] = new_target&.to_sym
    @target_type = new_target&.to_sym
    module_mapper = {parent_ticket: :ticket, parent_problem: :problem, parent_change: :change, parent_release: :release}
    @module_type = module_mapper[@target_type] if @module_type == :ittask && @target_type != :task
    changes[:target] = [old_target, new_target] if old_target != new_target && @module_type != :configitem
    capture_proceed_when_changes(node_changes, changes)
    old_actions = node_changes.dig(0, :actions) || {}
    new_actions = node_changes.dig(1, :actions) || {}
    old_actions = {} if old_target != new_target
    changes.merge!(compare_fields_by_position(old_actions, new_actions)) if old_actions.present? || new_actions.present?
    changes
  end

  def get_sanitized_action_value(action)
    return action[:multilevel_label] unless action[:name] == 'set_nested_fields'
    if action[:parent_type] == 'subflow'
      subflow = workflow.nodes.subflows.find_by(wf_node: action[:parent_value]).node_mapping.workflow
      field = subflow.subflow_defs.first.output_data.find { |key| key[:key] == action[:value].split(".")[0] }
    else
      field = workflow.subflow_defs.first.input_data.find { |key| key[:key] == action[:value].split(".")[0] }
    end
    "#{action[:multilevel_key]}.#{field[:label]}"
  end

  def reader_placeholder_row_for_audit?(reader)
    reader_placeholder_row_eligible?(reader)
  end

  def reader_send_email_field_bucket(reader)
    fn = reader[:fieldName] || reader['fieldName']
    fn.present? ? fn.to_sym : nil
  end

  def dedupe_preserve_order(values)
    seen = {}
    Array(values).each_with_object([]) do |x, acc|
      key = x.is_a?(String) ? x : x.object_id
      next if seen[key]
      seen[key] = true
      acc << x
    end
  end

  # Remove reader/subflow placeholder tokens from a To/CC/BCC :user list so we do not keep both
  # the raw token (e.g. R1.field) and the same label from user_hash concat / resolution (duplicates).
  def strip_matching_reader_tokens_from_send_email_users!(users, action, bucket)
    return if users.blank?
    readers_raw = action[:readers] || action['readers']
    Array(readers_raw).each do |raw|
      reader = raw.is_a?(Hash) ? raw.symbolize_keys : nil
      next if reader.blank?
      next unless reader_placeholder_row_for_audit?(reader)
      next unless reader_send_email_field_bucket(reader) == bucket

      rv = reader[:value].presence || reader['value'].presence
      users.reject! { |u| u == rv || u.to_s == rv.to_s } if rv.present?

      rid = reader[:id]
      if rid.present?
        users.reject! { |u| u == rid || u.to_s == rid.to_s }
      end
    end
  end

  def resolve_send_email_external_emails!(action)
    readers_raw = action[:readers] || action['readers']
    entries = reader_rows_for_placeholder_resolution(readers_raw)
    Workflow::BaseSendEmailTransformer.email_options.each do |bucket|
      h = action[bucket] || action[bucket.to_s]
      next unless h.is_a?(Hash)
      raw = h[:external_emails] || h['external_emails']
      next if raw.blank?
      bucket_entries = entries.select do |r|
        b = reader_send_email_field_bucket(r)
        b.nil? || b == bucket
      end
      use_entries = bucket_entries.presence || entries
      if raw.is_a?(Array)
        resolved = raw.map { |e| resolve_reader_placeholder_value(e.to_s, use_entries) }
        resolved = dedupe_preserve_order(resolved)
        h[:external_emails] = resolved
        h['external_emails'] = resolved if h.key?('external_emails')
      else
        resolved = resolve_reader_placeholder_value(raw.to_s, use_entries)
        h[:external_emails] = resolved
        h['external_emails'] = resolved if h.key?('external_emails')
      end
    end
  end

  def resolve_send_email_reader_user_tokens(action)
    readers_raw = action[:readers] || action['readers']
    all_entries = reader_rows_for_placeholder_resolution(readers_raw)
    return if all_entries.blank?
    Workflow::BaseSendEmailTransformer.email_options.each do |bucket|
      h = action[bucket] || action[bucket.to_s]
      next unless h.is_a?(Hash)
      users = h[:user] || h['user']
      next if users.blank?
      bucket_entries = all_entries.select do |r|
        b = reader_send_email_field_bucket(r)
        b.nil? || b == bucket
      end
      entries_for_resolve = bucket_entries.presence || all_entries
      resolved = Array(users).map { |u| resolve_reader_placeholder_value(u, entries_for_resolve) }
      resolved = dedupe_preserve_order(resolved)
      if h.key?(:user) || h.key?('user')
        h[:user] = resolved
        h['user'] = resolved if h.key?('user')
      end
    end
  end

  def sanitize_params_for_email_based_actions(action)
    name = (action[:name] || action['name']).to_s
    readers_raw = action[:readers] || action['readers']
    return if readers_raw.blank?
    action[:readers] = readers_raw if action[:readers].blank?

    unless name == 'send_email_to'
      apply_send_email_agent_group_reader_resolution!(action, name, readers_raw)
      return
    end

    strip_reader_tokens_from_all_send_email_buckets!(action)
    merge_eligible_reader_names_into_send_email_user_buckets!(action, readers_raw)
    resolve_send_email_reader_user_tokens(action)
    resolve_send_email_external_emails!(action)
  end

  def sanitize_params_for_add_watcher(action)
    readers_raw = action[:readers] || action['readers']
    return if readers_raw.blank?
    Array(readers_raw).each do |raw|
      next unless raw.is_a?(Hash)
      reader = raw.symbolize_keys
      next unless reader[:id].eql?(INPUT_DATA) || reader[:parent].eql?('subflow') || reader[:parent].to_s == 'reader' || reader[:id].to_s.match?(/\AR\d+/i)
      val = action[:value] || action['value']
      if val.is_a?(Array)
        arr = val.dup
        arr.delete(reader[:value])
        arr.delete(reader[:value].to_s)
        arr << reader[:name]
        action[:value] = arr
        action.delete('value')
      elsif val.present? && val.to_s == reader[:value].to_s
        action[:value] = reader[:name]
        action.delete('value')
      end
    end
  end

  # Stack / API payloads use string keys; mirror add_watcher so CC tokens map to reader labels for audit.
  def sanitize_params_for_add_a_cc(action)
    readers_raw = action[:readers] || action['readers']
    return if readers_raw.blank?
    Array(readers_raw).each do |raw|
      next unless raw.is_a?(Hash)
      reader = raw.symbolize_keys
      next unless reader_placeholder_row_for_audit?(reader)
      rv = reader[:value]
      next if rv.blank?
      val = action[:value] || action['value']
      if val.is_a?(Array)
        arr = val.dup
        arr.delete(rv)
        arr.delete(rv.to_s)
        arr << reader[:name]
        action[:value] = arr
        action.delete('value')
      elsif val.present? && val.to_s == rv.to_s
        action[:value] = reader[:name]
        action.delete('value')
      end
    end
  end

  def sanitize_params_for_reader(action)
    readers_raw = action[:readers] || action['readers']
    ml = action[:multilevel_label] || action['multilevel_label']
    return action if readers_raw.blank? && ml.blank?
    entries = reader_rows_for_placeholder_resolution(readers_raw)
    if entries.present?
      READER_AUDIT_PLACEHOLDER_KEYS.each do |key|
        next unless action.key?(key) || action.key?(key.to_s)
        raw = action[key] || action[key.to_s]
        resolved = deep_resolve_reader_placeholder(raw, entries)
        action[key] = resolved
        action[key.to_s] = resolved if action.key?(key.to_s)
      end
    end
    if ml.present?
      action[:value] = ml
      action['value'] = ml if action.key?('value')
    end
    action
  end

  def sanitize_params(action, parent_type_value)
    return action if action.empty?
    name = (action[:name] || action['name']).to_s
    readers_raw = action[:readers] || action['readers']
    if %w[send_email_to send_email_to_agent send_email_to_group].include?(name)
      sanitize_params_for_email_based_actions(action) if readers_raw.present?
    elsif name == 'add_watcher'
      sanitize_params_for_add_watcher(action) if readers_raw.present?
    elsif name == 'add_a_cc'
      sanitize_params_for_add_a_cc(action) if readers_raw.present?
    elsif parent_type_value.to_s == 'reader'
      sanitize_params_for_reader(action)
    elsif %w[input subflow].include?(parent_type_value)
      action[:value] = get_sanitized_action_value(action)
    end
    action
  end

  def compare_field_values(old_action, new_action, position)
    parent_type_value = old_action[:parent_type] || new_action[:parent_type]
    action_name_str = (old_action[:name] || new_action[:name]).to_s
    readers_in_action = (old_action[:readers] || old_action['readers']).present? ||
                        (new_action[:readers] || new_action['readers']).present?
    send_emailish = %w[send_email_to send_email_to_agent send_email_to_group].include?(action_name_str)
    if Account.current.er_subflow_list? || parent_type_value.to_s == 'reader' || readers_in_action || send_emailish
      old_action = sanitize_params(old_action, parent_type_value)
      new_action = sanitize_params(new_action, parent_type_value)
    end
    action_changes = {}
    if Import::CustomField::MULTISELECT_TYPES.include?(old_action[:field_type]) || Import::CustomField::MULTISELECT_TYPES.include?(new_action[:field_type])
      target_action_name = multiselect_action_name(old_action, new_action)
    else
      target_action_name = (old_action[:name] || new_action[:name]).to_sym
    end
    target_action_changes, target_action_name = compare_field_values_branch(target_action_name, old_action, new_action)
    action_changes["#{position}_#{target_action_name}"] = target_action_changes if target_action_changes.present?
    action_changes
  end

  def multiselect_action_name(old_action, new_action)
    action = old_action[:name].present? ? old_action : new_action
    return action[:name].split('___')[1].to_sym if action[:name].split('___')[0].eql?('append') || action[:name].split('___')[0].eql?('remove')
    return action[:name].to_sym
  end

  def get_status_changes(old_action, new_action)
    status_changes = build_dropdown_changes(old_action, new_action)
    status_changes[:name] = status_changes[:id].map { |value| get_status_for_module(value, target_type_value) } if status_changes.present?
    status_changes
  end

  def target_type_value
    case @target_type
    when :ticket, :associated_child_tickets, :parent_ticket, :associated_tickets, :associated_successor_tickets
      :ticket
    when :problem, :associated_problems, :parent_problem
      :problem
    when :associated_changes, :change, :parent_change
      :change
    when :release, :parent_release
      :release
    end
  end

  def get_source_changes(old_action, new_action)
    ticket_source_changes = build_dropdown_changes(old_action, new_action)
    ticket_source_changes[:name] = ticket_source_changes[:id].map { |value| ticket_source(value) } if ticket_source_changes.present?
    ticket_source_changes
  end

  def reader_audit_field_compare_value(action)
    return nil if action.blank?
    return action[:multilevel_label] if action[:parent_type].to_s == 'reader' && action[:multilevel_label].present?
    action[:value]
  end

  def reader_audit_field_display_value(action)
    reader_audit_field_compare_value(action)
  end

  def get_custom_field_changes(old_action, new_action, action_name)
    # {:name=>"custom_drop_down_1591866594", :value=>"Second Choice", :field_type=>"custom_dropdown"}
    return if reader_audit_field_compare_value(old_action) == reader_audit_field_compare_value(new_action)
    changes = {}
    # model changes has field name for custom fields, so fetched label for it
    field_type_from_db, changes[:field_name] = custom_field_type_and_label_for_module(action_name)
    field_type = get_custom_field_type_for_module(old_action, new_action, field_type_from_db)
    changes[:field_name] = deleted_field_label(changes[:field_name], field_type, changes)

    apply_custom_field_type_mutations!(old_action, new_action, field_type, field_type_from_db, changes)
    changes[:setter] = old_action[:setter] || new_action[:setter] if Import::CustomField::PREFIX_KEY_FIELDS.key?(field_type)
    reader_multilevel = (old_action[:parent_type].to_s == 'reader' || new_action[:parent_type].to_s == 'reader') &&
                        (old_action[:multilevel_label].present? || new_action[:multilevel_label].present?)
    return unless field_type.to_s.include?('custom_') || field_type == 'nested_field' || reader_multilevel
    merge_custom_field_value_diff!(changes, old_action, new_action, field_type_from_db, reader_multilevel)
    return changes, field_type
  end

  def get_custom_date_value(action)
    action.key?(:multilevel_key) ? action.dig(:multilevel_label) : action.key?(:sr_fields) ? action[:sr_fields].first[1].dig(:name) : action.dig(:value)
  end

  def get_custom_field_value_change(old_val, new_val, field_type_from_db)
    changes = {}
    default_hash = {'--' => I18n.t('any_val.any'), '' => I18n.t('none')}
    if @module_type == :configitem && AssetWorkflowUtil::SPECIAL_PLACEHOLDER_FIELDS.include?(field_type_from_db)
      changes[:id] = [old_val, new_val]
      changes[:value] = get_asset_field_changes(old_val, new_val, field_type_from_db)
    else
      changes[:value] = [default_hash[old_val] || old_val, default_hash[new_val] || new_val]
    end
    changes
  end

  def send_email_to_action_audit_display_name(action, action_name)
    return if action.nil? || !action.is_a?(Hash)
    et = action[:email_to] || action['email_to']
    return if et.blank?
    str = et.to_s
    readers = action[:readers] || action['readers']
    if readers.present?
      entries = reader_rows_for_placeholder_resolution(readers)
      resolved = resolve_reader_placeholder_value(str, entries)
      # Only treat as reader expansion when the placeholder changed; pure numeric ids still need a DB lookup.
      return resolved if resolved.present? && resolved != str
    end
    return str unless str.match?(/\A-?\d+\z/)
    table_name = get_table_name_for_field(action_name)
    return str if table_name.blank?
    field_hash = get_hash_based_on_field(action_name)
    pair = fetch_field_name_for_ids(et, et, table_name, field_hash)
    pair&.first
  end

  def compare_email_action_changes(action_name, old_action, new_action)
    case action_name
    when :send_email_to_agent, :send_email_to_group
      compare_send_email_to_agent_group_branch(action_name, old_action, new_action)
    when :responder_id, :user_id, :owner_id, :agent_id, :group_id, :department_id, :location_id, :workspace_id
      compare_responder_like_action_branch(action_name, old_action, new_action)
    when :send_approval_mail
      send("get_#{@module_type}_send_approval_changes", old_action, new_action, action_name)
    when :send_email_to
      (@module_type == :configitem) ? get_asset_send_email_to_changes(old_action, new_action, action_name) : get_send_email_to_changes(old_action, new_action, action_name)
    end
  end

  def get_nested_field_changes(old_action, new_action)
    # {:name=>"set_nested_fields", :field_type=>"nested_field", :value=>"category 1", :rule_type=>"nested_rule", \
    # :nested_rules=>[{:name=>"custom_nested_level2_1591866594", :value=>"subcategory 1"}, {:name=>"custom_nested_level3_1591866594", :value=>"item 1"}], \
    # :category_name=>"custom_nested_level1_1591866594"}]}
    field_type = old_action[:field_type] || new_action[:field_type]
    category_name = old_action[:category_name] || new_action[:category_name]
    old_category_list = get_nested_category_values(old_action, :value, :nested_rules)
    new_category_list = get_nested_category_values(new_action, :value, :nested_rules)
    return if old_category_list == new_category_list
    nested_field_changes = [old_category_list, new_category_list]
    changes = {}
    _field_type_from_db, changes[:field_name] = custom_field_type_and_label_for_module(category_name)
    changes[:field_name] = deleted_field_label(changes[:field_name], field_type, changes)

    category_name = 'custom_nested_field' if field_type == 'nested_field'
    changes[:value] = nested_field_changes
    return changes, category_name
  end

  def get_add_note_changes(old_action, new_action)
    # {:name=>"add_note", :private_add_note=>"true", :value_add_note8=>"FSAgentaudit bsj hf <pd12@yopmail.com>", \
    # :body_html_add_note8=>"<p><br></p>\n", :private_add_note8=>"true", :identity=>"add_note8"}
    note_changes = {}
    return if old_action[:name] == new_action[:name] && old_action[:private_add_note] == new_action[:private_add_note]
    note_changes[:operation] = old_action[:name] ? 'deleted' : 'created' if old_action[:name] != new_action[:name]
    old_note_type = old_action[:private_add_note] ? 'private' : 'public' if old_action[:name]
    new_note_type = new_action[:private_add_note] ? 'private' : 'public' if new_action[:name]
    note_changes[:note_type] = [old_note_type, new_note_type] if old_note_type != new_note_type
    note_changes
  end

  def get_add_watcher_changes(old_action, new_action, action_name = :add_watcher)
    # {:name=>"add_watcher", :value=>["1558", "1563"]} or {:name=>"add_watcher", :value=>"1558"}
    old_user_ids, new_user_ids = preprocess_user_ids(old_action, new_action)
    return if (old_user_ids || []).sort == (new_user_ids || []).sort
    watcher_hash = get_field_changes(old_user_ids, new_user_ids, action_name)
    watcher_hash[:name] = [get_user_emails(old_user_ids, action_name, old_action), get_user_emails(new_user_ids, action_name, new_action)]
    watcher_hash
  end

  def get_trigger_webhook_changes(old_action, new_action)
    # {:name=>"trigger_webhook", :request_type=>"1", :url=>"https://paper.dropbox.com/doc"}
    (old_action[:url] == new_action[:url]) ? nil : {url: [old_action[:url], new_action[:url]]}
  end

  def get_add_task_changes(old_action, new_action)
    # {:name=>"add_task", :title=>"task_created", :note=>"", :group_belongs=>"", :assign_to=>"", :due_in=>"1800", :notify_before=>"0", :add_task12=>"task_created", :identity=>"add_task12"}
    (old_action[:title] == new_action[:title]) ? nil : {title: [old_action[:title], new_action[:title]]}
  end

  def get_add_a_cc_changes(old_action, new_action, action_name = :add_a_cc)
    if Account.current.er_wf_cc_to?
      cc_email_hash = {}
      old_user_ids, new_user_ids = preprocess_user_ids(old_action, new_action)
      %i(value rg_list ag_list sr_lookup_fields lookup_data external_emails).each do |field|
        old_values = old_action[field] || old_action[field.to_s] || []
        new_values = new_action[field] || new_action[field.to_s] || []
        old_values = Array(old_values)
        new_values = Array(new_values)
        next if (new_values.blank? && old_values.blank?) || old_values.sort == new_values.sort
        cc_email_hash[:name] = [build_cc_emails(old_user_ids, old_action, action_name), build_cc_emails(new_user_ids, new_action, action_name)]
      end
      cc_email_hash
    else
      ov = old_action[:value] || old_action['value']
      nv = new_action[:value] || new_action['value']
      (ov == nv) ? nil : [ov, nv]
    end
  end

  def build_cc_emails(user_ids, action, action_name)
    action = action.with_indifferent_access if action.is_a?(Hash)
    email_list = []
    email_list << fetch_user_emails(user_ids, action_name, action)
    email_list << fetch_requester_group_names(action)
    email_list << fetch_agent_group_names(action)
    email_list << fetch_lookup_field_names(action)
    email_list << fetch_external_emails(action)
    normalize_email_list(email_list)
  end

  def get_add_tag_changes(old_action, new_action)
    # {:name=>"add_tag", :value=>"tagged_priority_ticket"}
    (old_action[:value] == new_action[:value]) ? nil : [old_action[:value], new_action[:value]]
  end

  def get_add_responder_group_changes(old_action, new_action)
    (old_action[:value] == new_action[:value]) ? nil : [old_action[:value], new_action[:value]]
  end

  def get_remove_tag_changes(old_action, new_action)
    # {:name=>"remove_tag", :value=>["ticket_tags", "urgency_tags"]}
    (old_action[:value] == new_action[:value]) ? nil : [old_action[:value], new_action[:value]]
  end

  def get_ticket_send_approval_changes(old_action, new_action, action_name)
    # {:name=>"send_approval_mail", :value=>["-3", "1581"], :email_from=>"53", :approval_type=>"3"}
    send_approval_changes = {}
    old_user_ids, new_user_ids = preprocess_user_ids(old_action, new_action)
    sorted_old_user_ids = (old_user_ids || []).sort
    sorted_new_user_ids = (new_user_ids || []).sort
    old_action[:approval_type], new_action[:approval_type] = sanitize_approval_types(old_action[:approval_type], new_action[:approval_type]) if Account.current.parallel_approvals? || Account.current.er_wf_approval_group_ui_migration?
    return ticket_request_for_approval_changes(action_name, old_user_ids, new_user_ids, old_action, new_action) if Account.current.parallel_approvals?
    return if old_action[:approval_type] == new_action[:approval_type] && sorted_old_user_ids == sorted_new_user_ids
    if sorted_old_user_ids != sorted_new_user_ids
      send_approval_changes[:id] = [old_user_ids, new_user_ids]
      send_approval_changes[:mail_list] = [get_user_emails(old_user_ids, action_name, old_action).compact, get_user_emails(new_user_ids, action_name, new_action).compact]
    else
      # if approval type changes, need to display approval list too. So send approval list info
      send_approval_changes[:approver_list] = get_user_emails(old_user_ids, action_name)
    end
    send_approval_changes[:approval_type] = [old_action[:approval_type], new_action[:approval_type]] if sorted_new_user_ids.count > 1
    send_approval_changes
  end

  def ticket_request_for_approval_changes(action_name, old_user_ids, new_user_ids, old_action, new_action)
    request_for_approval_changes = {}
    approval_group_name_changes(request_for_approval_changes, old_action, new_action)
    approval_group_template_changes(request_for_approval_changes, old_action, new_action)
    approval_group_approval_type_changes(request_for_approval_changes, old_action, new_action)
    sorted_old_user_ids = (old_user_ids || []).sort
    sorted_new_user_ids = (new_user_ids || []).sort
    request_for_approval_changes[:mail_list] = [get_user_emails(old_user_ids, action_name, old_action).compact, get_user_emails(new_user_ids, action_name, new_action).compact] if sorted_old_user_ids != sorted_new_user_ids
    request_for_approval_changes
  end

  def sanitize_approval_types(old_appr, new_appr)
    old_appr = old_appr.nil? ? old_appr : old_appr.to_s
    new_appr = new_appr.nil? ? new_appr : new_appr.to_s
    [old_appr, new_appr]
  end

  def get_lookup_values(action)
    if action&.dig(:meta, :sr_lookup_fields).present?
      sr_lookup_value = []
      action.dig(:meta, :sr_lookup_fields).each do |_item, field|
        field.each do |_field_name, meta|
          sr_lookup_value << meta[:name]
        end
      end
      return sr_lookup_value
    elsif action&.dig(:sr_lookup_fields).present?
      action[:sr_lookup_fields].first[1].map { |x| x[:name] }
    end
  end

  def get_change_send_approval_changes(old_action, new_action, action_name)
    # for company head and reporting manager what approval_type received
    # {"name": "send_approval_mail","value": {"709":["1200","1192"], :approval_type=>"3"}
    send_approval_changes = {}
    if old_action.dig(:meta).nil?
      old_cab_group, old_user_ids = get_cab_user_ids_from_hash(old_action[:value])
      old_user_ids = preprocess_subflow_based_user_ids(old_user_ids, old_action) if Account.current.er_subflow_list?
    else
      old_cab_group, old_user_ids = fetch_from_approval_v2(old_action)
    end
    if new_action.dig(:meta).nil?
      new_cab_group, new_user_ids = get_cab_user_ids_from_hash(new_action[:value])
      new_user_ids = preprocess_subflow_based_user_ids(new_user_ids, new_action) if Account.current.er_subflow_list?
    else
      new_cab_group, new_user_ids = fetch_from_approval_v2(new_action)
    end
    old_cab_group = Array.wrap(old_cab_group).map(&:to_s)
    new_cab_group = Array.wrap(new_cab_group).map(&:to_s)
    old_action[:approval_type], new_action[:approval_type] = sanitize_approval_types(old_action[:approval_type], new_action[:approval_type]) if Account.current.parallel_approvals? || Account.current.er_wf_approval_group_ui_migration?
    return change_request_for_approval_changes(old_action, new_action, action_name, old_cab_group, old_user_ids, new_cab_group, new_user_ids) if Account.current.parallel_approvals?
    return if old_action[:approval_type] == new_action[:approval_type] && old_cab_group == new_cab_group && old_user_ids&.sort == new_user_ids&.sort

    if old_cab_group != new_cab_group || old_user_ids != new_user_ids
      send_approval_changes[:mail_list] = [build_send_approval_to_user_cab_info(old_cab_group, old_user_ids, action_name, old_action), build_send_approval_to_user_cab_info(new_cab_group, new_user_ids, action_name, new_action)]
    else
      # if approval type changes, need to display approval list too. So send approval list info
      send_approval_changes[:approver_list] = build_send_approval_to_user_cab_info(old_cab_group, old_user_ids, action_name, old_action)
    end
    send_approval_changes[:approval_type] = [old_action[:approval_type], new_action[:approval_type]] if all_approval_data_count(new_user_ids, new_action) > 1
    send_approval_changes
  end

  def change_request_for_approval_changes(old_action, new_action, action_name, old_cab_group, old_user_ids, new_cab_group, new_user_ids)
    request_for_approval_changes = {}
    approval_group_name_changes(request_for_approval_changes, old_action, new_action)
    approval_group_template_changes(request_for_approval_changes, old_action, new_action)
    approval_group_approval_type_changes(request_for_approval_changes, old_action, new_action)
    request_for_approval_changes[:mail_list] = [build_send_approval_to_user_cab_info(old_cab_group, old_user_ids, action_name, old_action), build_send_approval_to_user_cab_info(new_cab_group, new_user_ids, action_name, new_action)] if old_cab_group != new_cab_group || old_user_ids != new_user_ids
    request_for_approval_changes
  end

  def get_cab_user_ids_from_hash(action_value)
    return if action_value.nil?
    # received changes in below formats:
    # {"name": "send_approval_mail","value": {"709":["1200","1192"]} (cab group with multiple users)
    # {"name": "send_approval_mail","value":{"849":"1562"}} (cab group with single user)
    # {"name": "send_approval_mail","value":"1558"} (send approval to only one user)
    if action_value.is_a?(Hash)
      if (WF_CHANGE_APPROVAL_KEYS & action_value.keys).length != 0
        cab_group = action_value[:cab_data] if action_value[:cab_data].present?
        if cab_group&.is_a?(Array)
          cab_group.compact!
          cab_group.sort
        end
        user_ids = []
        user_ids << action_value[:cab_agents]
        user_ids << action_value[:user_data]
        user_ids.flatten!
        user_ids.compact!
        user_ids.uniq!
      else
        cab_group = action_value.keys[0].to_s
        user_ids = Array(action_value.values[0])
      end
    else
      user_ids = Array(action_value)
    end
    [cab_group, user_ids.sort]
  end

  def fetch_from_approval_v2(action)
    user_types = %w[const_users cab_agents user_data]
    cab_group = action.dig(:meta, :cab_data) || []
    user_ids = []
    action[:value] = preprocess_subflow_based_user_ids(action[:value], action) if Account.current.er_subflow_list?
    action[:value].each do |item|
      user_ids << item[:value].to_s if user_types.include?(item[:type]) || (Account.current.er_subflow_list? && item[:type].eql?('readers') && (item[:value].start_with?("#{INPUT_DATA}.") || item[:value].match?(SUBFLOW_MULTILEVEL_LABEL_REGEX)))
    end
    [cab_group, user_ids.uniq]
  end

  def get_asset_send_email_to_changes(old_action, new_action, action_name)
    send_email_to_changes = {}
    old_user_ids = get_user_ids_for_email(old_action[:email_to])
    new_user_ids = get_user_ids_for_email(new_action[:email_to])
    return if old_user_ids == new_user_ids
    send_email_to_changes[:user] = [old_user_ids, new_user_ids]
    send_email_to_changes[:email_to] = [get_user_emails(old_user_ids, action_name), get_user_emails(new_user_ids, action_name)]
    send_email_to_changes
  end

  def get_user_ids_for_email(data)
    return data&.split(',')&.sort unless data.is_a?(Hash)
    u = data[:user] || data['user']
    u&.sort
  end

  # Stack / API payloads nest buckets under string keys ("email_to", "user").
  def send_email_bucket_hash(action, email_type)
    return {}.with_indifferent_access unless action.is_a?(Hash)
    h = action[email_type] || action[email_type.to_s]
    return {}.with_indifferent_access unless h.is_a?(Hash)
    h.with_indifferent_access
  end

  def get_send_email_to_changes(old_action, new_action, action_name)
    # Ticket: {:name=>"send_email_to", :email_from=>"53", :email_to=>{:user=>["-2", "1200"], :rg_list=>["1250"]}, :email_subject=>"Please approve", :email_body=>"<p>Email contents</p>\n"}
    # Change: {:name=>"send_email_to", :email_from=>"53", :email_to=>{:user=>["-2", "1200"], :cab=>["709"]}, :email_subject=>"Please approve", :email_body=>"<p>Email contents</p>\n"}
    send_email_to_changes = Workflow::BaseSendEmailTransformer.email_options.each_with_object({}) do |email_type, send_email_to_changes|
      send_email_to_changes[email_type] ||= {}
      old_bucket = send_email_bucket_hash(old_action, email_type)
      new_bucket = send_email_bucket_hash(new_action, email_type)
      SEND_EMAIL_TO_BUCKET_FIELD_KEYS.each do |field|
        old_ids = old_bucket[field]
        new_ids = new_bucket[field]
        old_cmp = normalize_send_email_field_for_diff(old_ids)
        new_cmp = normalize_send_email_field_for_diff(new_ids)
        send_email_to_changes[email_type][field] = [old_ids, new_ids] if old_cmp != new_cmp
      end
    end
    return if send_email_to_changes.all? { |_key, values| values.blank? }
    Workflow::BaseSendEmailTransformer.email_options.each do |email_type|
      send_email_to_changes[email_type] = [
        build_send_email_to_emails(send_email_bucket_hash(old_action, email_type), action_name, old_action, email_type),
        build_send_email_to_emails(send_email_bucket_hash(new_action, email_type), action_name, new_action, email_type)
      ]
    end
    send_email_to_changes
  end

  def normalize_send_email_field_for_diff(val)
    case val
    when nil
      ''
    when String
      val.strip
    when Array
      val.map(&:to_s).map(&:strip).reject(&:blank?).sort
    else
      val.to_s
    end
  end

  def build_send_email_to_emails(action, action_name, full_action = nil, bucket = nil)
    action = action.with_indifferent_access if action.is_a?(Hash)
    return [] if action.blank?
    readers_raw = full_action.is_a?(Hash) ? (full_action[:readers] || full_action['readers']) : nil
    entries = reader_rows_for_placeholder_resolution(readers_raw)
    email_list = Array(get_user_emails(action[:user], action_name, full_action || action, send_email_bucket: bucket)).compact
    email_list << account.requester_groups.where(id: action[:rg_list]).pluck(:name) if action[:rg_list].present?
    email_list << account.groups.where(id: action[:ag_list]).pluck(:name) if action[:ag_list].present?
    email_list << account.cabs.where(id: action[:cab]).pluck(:name) if action[:cab].present?
    email_list << get_lookup_values(action) if action[:sr_lookup_fields].present?
    email_list << fetch_lookup_values(action) if (@module_type == TICKET_MODULE_TYPE || @module_type == CHANGE_MODULE_TYPE) && action[:lookup_data].present?
    append_send_email_external_placeholders!(email_list, action, entries, bucket)
    normalize_email_list(email_list)
  end

  def build_send_approval_to_user_cab_info(cab_group, user_ids, action_name, action = nil)
    return if cab_group.blank? && user_ids.blank? && !lookup_data_present?(action)
    user_info = {}
    user_info[:cab_id] = cab_group
    user_info[:user_ids] = user_ids
    user_info[:user_list] = get_user_emails(user_ids, action_name, action).compact
    user_info[:cab_name] = account.cabs.where(id: cab_group).pluck(:name) if cab_group.present?
    user_info
  end

  def preprocess_reader_tokens_for_user_emails(users_list, action, bucket = nil)
    readers_raw = action[:readers] || action['readers']
    return users_list if readers_raw.blank?
    all_entries = reader_rows_for_placeholder_resolution(readers_raw)
    entries =
      if bucket.present?
        scoped = all_entries.select { |r| (b = reader_send_email_field_bucket(r)).nil? || b == bucket }
        scoped.presence || all_entries
      else
        all_entries
      end
    eligible = entries.select { |r| reader_placeholder_row_for_audit?(r) }
    return users_list if eligible.blank?
    Array(users_list).map { |u| resolve_reader_placeholder_value(u.is_a?(String) ? u : u.to_s, eligible) }
  end

  def get_user_emails(users_list, action_name, action = nil, send_email_bucket: nil)
    return if users_list.nil? && !lookup_data_present?(action)
    users_list = preprocess_reader_tokens_for_user_emails(users_list, action, send_email_bucket) if users_list.present? && action.is_a?(Hash)
    users_list = Array(users_list)
    emails_hash = get_hash_based_on_field(action_name)
    email_list = []
    subflow_based_users = Account.current.er_subflow_list? ? extract_subflow_based_users_from_list(users_list) : nil
    user_ids = users_list - emails_hash.keys
    user_ids -= subflow_based_users if subflow_based_users.present?
    append_user_emails_for_ids!(email_list, user_ids, action_name)
    append_hash_default_emails!(email_list, users_list, emails_hash)
    email_list << subflow_based_users if subflow_based_users.present?
    email_list << get_lookup_values(action)
    email_list << fetch_lookup_values(action) if action.is_a?(Hash) && (@module_type.eql?(:ticket) || @module_type.eql?(:change)) && action[:lookup_data].present?
    email_list << fetch_approval_lookup_values(action) if action.present?
    email_list.compact.flatten
  end

  def get_users_list(user_ids, action_name)
    if %i(set_requester set_request_for).include?(action_name)
      out = account.users.where(id: user_ids).select("id, name, #{User.last_name}, email, delta, deleted").collect(&:name_details)
      su = account.system_user_from_cache
      user_ids.detect { |uid| uid.present? && uid.to_s == su.try(:id).to_s } && (out << su.name_details)
      return out
    end

    # for send_email_to in all modules, send_approval_mail in tickets we have to display both name and email
    return account.users.where(id: user_ids).select("id, name, #{User.last_name}, email, delta, deleted").collect(&:name_details) if %i(send_email_to add_a_cc).include?(action_name) || @module_type == :ticket
    return account.users.where(id: user_ids).select("id, name, #{User.last_name}").collect { |u| u.name } if (@module_type == :change && action_name == :send_approval_mail) || action_name.eql?(:add_itil_watcher)
  end

  def fetch_approval_lookup_values(action)
    return unless action[:name].eql?('send_approval_mail') && action.dig(:meta, :lookup_data).present?

    lookup_data = action.dig(:meta, :lookup_data).keys.map(&:to_s)
    Account.current.safe_send("#{@module_type}_fields_from_cache").map { |field| RailsFullSanitizer.sanitize(field.label) if lookup_data.include?(field.name) && !field.is_default_field? }
  end

  def fetch_lookup_values(action)
    Account.current.safe_send("#{@module_type}_fields_from_cache").map { |field| RailsFullSanitizer.sanitize(field.label) if action[:lookup_data].include?(field.name) && !field.is_default_field? }.compact
  end

  def lookup_data_present?(action)
    action.present? && (action[:lookup_data].present? || action['lookup_data'].present?)
  end

  def all_approval_data_count(users, action)
    all_data = []
    all_data << users if users.present?
    all_data << action[:lookup_data] if lookup_data_present?(action)
    all_data.flatten!.length
  end

  def capture_proceed_when_changes(node_changes, changes)
    return unless Account.current.parallel_approvals?
    old_proceed_when = node_changes.dig(0, :proceed_when)
    new_proceed_when = node_changes.dig(1, :proceed_when)
    changes[:proceed_when] = [old_proceed_when, new_proceed_when] if old_proceed_when != new_proceed_when
  end

  def approval_group_name_changes(request_for_approval_changes, old_action, new_action)
    request_for_approval_changes[:approval_group_name] = [old_action[:group_name], new_action[:group_name]] if old_action[:group_name] != new_action[:group_name]
  end

  def approval_group_template_changes(request_for_approval_changes, old_action, new_action)
    request_for_approval_changes[:approval_group_template] = [old_action[:default_template], new_action[:default_template]] if old_action[:default_template] != new_action[:default_template]
  end

  def approval_group_approval_type_changes(request_for_approval_changes, old_action, new_action)
    request_for_approval_changes[:approval_type] = [old_action[:approval_type], new_action[:approval_type]] if old_action[:approval_type] != new_action[:approval_type]
  end

  def fetch_user_emails(user_ids, action_name, action)
    return [] if user_ids.blank?
    get_user_emails(user_ids, action_name, action)
  end

  def fetch_requester_group_names(action)
    return [] if action&.dig(:rg_list).blank?
    account.requester_groups.where(id: action[:rg_list]).pluck(:name)
  end

  def fetch_agent_group_names(action)
    return [] if action&.dig(:ag_list).blank?
    account.groups.where(id: action[:ag_list]).pluck(:name)
  end

  def fetch_lookup_field_names(action)
    results = []
    results << get_lookup_values(action) if action&.dig(:sr_lookup_fields).present?
    results << fetch_lookup_values(action) if action&.dig(:lookup_data).present?
    results
  end

  def fetch_external_emails(action)
    return [] if action&.dig(:external_emails).blank?
    normalize_email_list(action[:external_emails])
  end

  def normalize_email_list(values)
    Array(values).flatten.map do |value|
      next value unless value.is_a?(String)

      value.strip.sub(/\s*,\s*\z/, '')
    end.reject(&:blank?)
  end

  private

  def strip_reader_tokens_from_all_send_email_buckets!(action)
    Workflow::BaseSendEmailTransformer.email_options.each do |bucket|
      h = action[bucket] || action[bucket.to_s]
      next unless h.is_a?(Hash)
      users = h[:user] || h['user']
      next if users.blank?
      strip_matching_reader_tokens_from_send_email_users!(users, action, bucket)
    end
  end

  def merge_eligible_reader_names_into_send_email_user_buckets!(action, readers_raw)
    user_hash = build_send_email_reader_names_by_bucket(readers_raw)
    user_hash.each { |key, value| merge_reader_names_into_send_email_bucket!(action, key, value) }
  end

  def build_send_email_reader_names_by_bucket(readers_raw)
    user_hash = {}
    readers_raw.each do |raw|
      reader = raw.is_a?(Hash) ? raw.symbolize_keys : nil
      next if reader.blank?
      next unless reader_placeholder_row_for_audit?(reader)
      bucket = reader_send_email_field_bucket(reader)
      next if bucket.blank?
      user_hash[bucket] = (user_hash[bucket] || Set.new) << reader[:name]
    end
    user_hash
  end

  def merge_reader_names_into_send_email_bucket!(action, key, value)
    bucket_h = action[key] || action[key.to_s]
    return unless bucket_h.is_a?(Hash)
    return if value.blank?

    # After strip_matching_reader_tokens!, :user may be [] (e.g. only had "R1"); still merge reader labels.
    users = bucket_h[:user] || bucket_h['user']
    users = Array(users)
    bucket_h[:user] = users
    bucket_h['user'] = users if bucket_h.key?('user')
    users.delete(INPUT_DATA)
    users.reject! { |item| item.is_a?(String) && item.match?(SUBFLOW_LABEL_REGEX) }
    users.concat(value.to_a)
  end

  def apply_send_email_agent_group_reader_resolution!(action, name, readers_raw)
    return unless %w[send_email_to_agent send_email_to_group].include?(name)

    entries = reader_rows_for_placeholder_resolution(readers_raw)
    email_to = action[:email_to] || action['email_to']
    resolved = resolve_reader_placeholder_value(email_to, entries)
    if resolved.is_a?(String)
      stripped = resolved.strip
      if stripped.eql?(INPUT_DATA) || stripped.match?(SUBFLOW_LABEL_REGEX)
        fallback = Array(readers_raw).filter_map do |raw|
          raw.is_a?(Hash) ? raw.symbolize_keys[:name].presence : nil
        end.first
        resolved = fallback if fallback.present?
      end
    end
    action[:email_to] = resolved
    action['email_to'] = resolved if action.key?('email_to')
  end

  def compare_field_values_branch(target_action_name, old_action, new_action)
    case target_action_name
    when :priority, :impact, :ticket_type, :urgency, :release_type, :risk, :change_type, :notify_before, :due_in, :approval_status
      [build_dropdown_changes(old_action, new_action), target_action_name]
    when :set_nested_fields
      get_nested_field_changes(old_action, new_action)
    when :add_watcher, :add_note, :trigger_webhook, :add_task, :add_a_cc, :add_tag, :status, :source, :remove_tag, :add_responder_group
      [send("get_#{target_action_name}_changes", old_action, new_action), target_action_name]
    when :add_itil_watcher
      [get_add_watcher_changes(old_action, new_action, target_action_name), target_action_name]
    when :share_ticket_with, :set_requester, :set_request_for
      [get_add_watcher_changes(old_action, new_action, target_action_name), target_action_name]
    when :send_email_to_agent, :send_email_to_group, :send_approval_mail, :send_email_to, :responder_id, :user_id, :owner_id, :agent_id, :group_id, :department_id, :location_id, :workspace_id
      [compare_email_action_changes(target_action_name, old_action, new_action), target_action_name]
    when :send_email_to_requester, :itil_email_to_requester, :mark_as_spam, :delete_ticket, :skip_notification, :set_description
      [get_operation_type(old_action, new_action), target_action_name]
    when :due_by, :update_ticket_due_by, :end_of_life
      [[get_custom_date_value(old_action), get_custom_date_value(new_action)], target_action_name]
    when :generate_document
      [[old_action[:value], new_action[:value]], target_action_name]
    when :approval_chain_rule
      ch = [old_action[:value], new_action[:value]] if old_action[:value] != new_action[:value]
      [ch, target_action_name]
    else
      get_custom_field_changes(old_action, new_action, target_action_name)
    end
  end

  def compare_send_email_to_agent_group_branch(action_name, old_action, new_action)
    reader_parent = compare_send_email_to_agent_group_when_reader_parent(old_action, new_action)
    return reader_parent if reader_parent

    if [old_action, new_action].any? { |a| a.is_a?(Hash) && (a[:readers] || a['readers']).present? }
      return compare_send_email_to_agent_group_reader_ref_diff(action_name, old_action, new_action)
    end

    get_field_changes(old_action[:email_to], new_action[:email_to], action_name)
  end

  def compare_send_email_to_agent_group_when_reader_parent(old_action, new_action)
    return nil unless old_action[:parent_type].to_s == 'reader' || new_action[:parent_type].to_s == 'reader'

    old_to, new_to = old_action[:email_to], new_action[:email_to]
    { id: [old_to, new_to], name: [Array.wrap(old_to), Array.wrap(new_to)] }
  end

  def compare_send_email_to_agent_group_reader_ref_diff(action_name, old_action, new_action)
    old_n = old_action.is_a?(Hash) ? send_email_to_action_audit_display_name(old_action, action_name) : nil
    new_n = new_action.is_a?(Hash) ? send_email_to_action_audit_display_name(new_action, action_name) : nil
    old_i = old_action.is_a?(Hash) ? (old_action[:email_to] || old_action['email_to']) : nil
    new_i = new_action.is_a?(Hash) ? (new_action[:email_to] || new_action['email_to']) : nil
    return nil if old_i == new_i && old_n == new_n

    { id: [old_i, new_i], name: [Array.wrap(old_n), Array.wrap(new_n)] }
  end

  def compare_responder_like_action_branch(action_name, old_action, new_action)
    if old_action[:parent_type].to_s == 'reader' || new_action[:parent_type].to_s == 'reader'
      old_value = old_action[:multilevel_label].presence || old_action[:value] || old_action[:lookup_data]
      new_value = new_action[:multilevel_label].presence || new_action[:value] || new_action[:lookup_data]
      return { id: [old_value, new_value], name: [old_value, new_value] }
    end
    if Account.current.er_subflow_list? && ((old_action[:value].respond_to?(:include?) && old_action[:value].include?(INPUT_DATA)) || (new_action[:value].respond_to?(:include?) && new_action[:value].include?(INPUT_DATA)))
      return { id: [old_action[:value], new_action[:value]], name: [old_action[:value], new_action[:value]] }
    end
    val_hsh = get_field_changes(old_action[:value], new_action[:value], action_name)
    return val_hsh unless action_name.eql?(:responder_id) || action_name.eql?(:owner_id)
    old_value = old_action[:value] || old_action[:lookup_data]
    new_value = new_action[:value] || new_action[:lookup_data]
    { id: [old_value, new_value], name: [get_user_emails(Array(old_value), action_name, old_action), get_user_emails(Array(new_value), action_name, new_action)] }
  end

  def apply_custom_field_type_mutations!(old_action, new_action, field_type, field_type_from_db, changes)
    if field_type.eql?('custom_multi_select_dropdown')
      old_action[:value] = convert_ids_to_values(old_action[:value])
      new_action[:value] = convert_ids_to_values(new_action[:value])
    elsif %w(custom_multi_lookup custom_lookup).include?(field_type)
      if field_type.eql?('custom_multi_lookup')
        old_action[:name] = multiselect_action_name(old_action, {}).to_s if old_action[:name].present?
        new_action[:name] = multiselect_action_name({}, new_action).to_s if new_action[:name].present?
      end
      lookup_field_values(old_action) if old_action.present?
      lookup_field_values(new_action) if new_action.present?
    elsif field_type_from_db.eql?('custom_date')
      changes[:value] = [get_custom_date_value(old_action), get_custom_date_value(new_action)]
    end
  end

  def merge_custom_field_value_diff!(changes, old_action, new_action, field_type_from_db, reader_multilevel)
    return if field_type_from_db.eql?('custom_date')

    ov = reader_multilevel ? reader_audit_field_display_value(old_action) : old_action[:value]
    nv = reader_multilevel ? reader_audit_field_display_value(new_action) : new_action[:value]
    changes.merge!(get_custom_field_value_change(ov, nv, field_type_from_db))
  end

  def extract_subflow_based_users_from_list(users_list)
    users_list.filter { |user_id| user_id.is_a?(String) && (user_id.include?(INPUT_DATA) || user_id.include?('.')) }
  end

  def append_user_emails_for_ids!(email_list, user_ids, action_name)
    return unless user_ids.present?

    if %w[send_email_to add_a_cc].include?(action_name.to_s)
      db_user_ids = user_ids.select { |x| x.present? && x.to_s.match?(/\A-?\d+\z/) }
      reader_or_label_tokens = user_ids - db_user_ids
      email_list << get_users_list(db_user_ids, action_name) if db_user_ids.present?
      email_list << reader_or_label_tokens if reader_or_label_tokens.present?
    else
      email_list << get_users_list(user_ids, action_name)
    end
  end

  def append_hash_default_emails!(email_list, users_list, emails_hash)
    source_default_users = users_list & emails_hash.keys
    source_default_users.each { |source_item| email_list << emails_hash[source_item] }
  end

  def append_send_email_external_placeholders!(email_list, action, entries, bucket)
    raw_ex = action[:external_emails] || action['external_emails']
    return if raw_ex.blank?

    ex_entries = entries
    if ex_entries.present? && bucket
      scoped = ex_entries.select { |r| (b = reader_send_email_field_bucket(r)).nil? || b == bucket }
      ex_entries = scoped.presence || entries
    end
    if raw_ex.is_a?(Array)
      email_list << raw_ex.map { |e| resolve_reader_placeholder_value(e.to_s, ex_entries) }
    else
      email_list << resolve_reader_placeholder_value(raw_ex.to_s, ex_entries)
    end
  end
  # rubocop:enable all
end
