# frozen_string_literal: true

module ActivitiesLog::Transformers::ActivityTransformerHelper
  include Enrichment::Constant
  WORKFLOW_ENDS = '<b>Workflow Ends</b>'

  def get_subcontents_from_change_payload( transformed_changes )
    # in change create custom fields should come as sub activity
    sub_contents = []
    sub_contents << transformed_changes[:custom_fields] unless transformed_changes[:custom_fields].blank?
    sub_contents << transformed_changes[:modified_fields] unless transformed_changes[:modified_fields].blank?
    sub_contents
  end

  def populate_update_activity (transformed_objects, transformed_changes)
    # in change update custom fields should come as separate activity
    transformed_objects << transformed_changes[:content] unless transformed_changes[:content].blank?
    transformed_objects << transformed_changes[:custom_fields] unless transformed_changes[:custom_fields].blank?
    transformed_objects << transformed_changes[:modified_fields] unless transformed_changes[:modified_fields].blank?
  end

  def populate_note_activity (transformed_objects, activity, activity_object_changes)
    to_emails = []
    # changes are empty in api note creation so additional check
    if activity[:action].eql?('itil_note_create') && !activity_object_changes.nil? && !activity_object_changes[:to_emails].nil?
      activity_object_changes[:to_emails].last.each { |email| to_emails << parse_email(email)[:email] }
    end
    activity[:action] = 'itil_note_delete' if activity[:action].eql?('itil_note_update') && activity.dig(:content, :changes, :deleted, 1)
    transformed_objects << I18n.t("common_activities.note.#{activity[:action]}",  to_emails: (I18n.t('common_activities.note.to_emails', to_emails: to_emails.join(', ')) unless to_emails.empty?) )
  end

  def populate_attach_detach_activity(transformed_objects, content, key, modules)
    entity_id = content[:display_id]
    entity_name = CGI.escapeHTML(content[:subject] || content[:title])
    entity_link = entity_id.blank? ? bold_tag(entity_name) : generate_link({ type: modules[content[:type]], id: entity_id, name: entity_name })
    transformed_objects << I18n.t("common_activities.#{key}",  link: entity_link, type: I18n.t("modules.#{modules[content[:type]]}") )
  end

  def populate_assets_activity (transformed_objects, content, key = 'assets')
    if content[:added]
      assets_linked = []
      content[:added].each do |asset|
        assets_linked << generate_link({ type: :asset, name: asset[:name], id: asset[:id] || asset[:display_id] })
      end
      transformed_objects << I18n.t("common_activities.#{key}.added",  link: assets_linked.to_sentence )
    else
      transformed_objects << I18n.t("common_activities.#{key}.removed",  link: generate_link({ type: :asset, name: content[:removed][:name], id: content[:removed][:id] || content[:removed][:display_id] }))
    end
  end

  def populate_itam_association_activity (type, content, transformed_objects)
    action = content.keys.first # the action is always either added or removed
    link = generate_link({ type: type, name: content[action][:name], id: content[action][:id] })
    transformed_objects << I18n.t("common_activities.#{type}.#{action}", link: link)
  end

  def populate_custom_fields_activity (transformed_data, activity_object_changes, key)
    custom_fields = []
    modified_fields = []

    activity_object_changes[key].each do |custom_field|
      custom_field_value = custom_field[:value].last
      custom_field_name = custom_label(custom_field[:name])
      value = is_valid_date?(custom_field_value) ? account_format_date_in_user_time_zone(custom_field_value, {include_year: true}) : custom_field_value
      if value == MODIFIED_FIELD
        modified_fields << I18n.t('common_activities.custom_text_fields',  field_name: custom_field_name )
      elsif value.is_a?(Array)
        val_changed = value.blank? ? NONE : (value.map { |val| custom_label(val) }).to_sentence
        custom_fields << I18n.t('common_activities.custom_fields', field_name: custom_field_name.to_s, field_value: bold_tag(val_changed))
      else
        value = custom_label(value, (custom_field_value.is_a?(String) && !is_valid_date?(custom_field_value)))
        custom_fields << I18n.t('common_activities.custom_fields',  field_name: custom_field_name, field_value: value )
      end
    end

    transformed_data[:custom_fields] = custom_fields.to_sentence unless custom_fields.empty?
    (transformed_data[:modified_fields] ||= []) << modified_fields.to_sentence unless modified_fields.empty?

  end

  def populate_custom_fields_system_activity (transformed_objects, activity_object_changes, key)
    custom_fields = []
    modified_fields = []
    activity_object_changes[key].each do |field|
      value = field[:value]
      custom_field_name = custom_label(field[:name])
      if value == MODIFIED_FIELD
        modified_fields << I18n.t('common_activities.custom_text_fields',  field_name: custom_field_name )
      elsif value.is_a?(Array)
        val_changed = value.blank? ? NONE : (value.map { |val| custom_label(val) }).to_sentence
        operation_type = field[:operation_type]
        if operation_type.present?
          custom_fields << I18n.t("ticket_activities.#{operation_type}_options", content: val_changed, field_name: custom_field_name.to_s)
        else
          custom_fields << I18n.t('common_activities.custom_fields', field_name: custom_field_name.to_s, field_value: bold_tag(val_changed))
        end
      else
        if field[:field_type].eql?('custom_date') || field[:field_type].eql?('custom_date_time')
          value = transform_date_value(field)
        else
          value = custom_label(value, value.is_a?(String))
        end
        custom_fields << I18n.t('common_activities.custom_fields',  field_name: custom_field_name, field_value: value )
      end
    end
    transformed_objects << custom_fields.join(', ') unless custom_fields.empty?
    transformed_objects << modified_fields.join(', ') unless modified_fields.empty?
  end

  def populate_owner_group_activity(transformed_objects, activity_object_changes, content, key)
    key = key.to_s.split('_').first.to_sym
    id_changes = activity_object_changes["#{key}_id".to_sym]
    contents = (
    if id_changes.nil?
      # this check is for migration case where group might not exist in DB
      content
    elsif id_changes.last.nil?
      I18n.t('none')
    else
      args = { type: key, id: activity_object_changes["#{key}_id".to_sym].last, name: content }
      args.merge!({ workspace_id: activity_object_changes[:group_workspace_id] }) if key == :group
      generate_link(args)
    end
    )
    transformed_objects << I18n.t("common_activities.#{key}",  content: contents )
  end

  def populate_group_system_activity (transformed_objects, activity_object_changes, key)
    valid_id = activity_object_changes[key][:id] != 0
    args = { type: key, id: activity_object_changes[key][:id], name: activity_object_changes[key][:name] }
    args.merge!({ workspace_id: activity_object_changes[key][:workspace_id] }) if valid_id
    gen_link = valid_id ? generate_link(args) : bold_tag(activity_object_changes[key][:name])
    transformed_objects << I18n.t("common_activities.#{key}",  content: gen_link )
  end

  def populate_agent_system_activity(transformed_objects, activity_object_changes, key)
    valid_record = activity_object_changes[key][:id] != 0
    gen_link = valid_record ? (generate_link({
                                                 type: key,
                                                 id: activity_object_changes[key][:id].to_i,
                                                 name: activity_object_changes[key][:name]
                                             })) : bold_tag(activity_object_changes[key][:name])
    responder_content = I18n.t("common_activities.#{key}",  content: gen_link )
    if activity_object_changes[key][:failure_message].present?
      responder_content.concat(activity_object_changes[key][:failure_message])
    end
    transformed_objects << responder_content
  end

  def populate_email_system_activity(transformed_objects, activity_object_changes, key)
    collection = activity_object_changes[key].map do |property|
      generate_link({ type: (key == :send_email_to_group) ? :group : :user , id: property[:id], name: property[:name] })
    end
    transformed_objects << I18n.t("common_activities.system_changes.#{key}",  collection: collection.join(', ') )
  end

  def populate_workflow_activity(transformed_objects, activity)
    if activity[:content][:system_changes][:properties][:waiting_event_names].present?
      transformed_objects << I18n.t('common_activities.system.workflow_waiting',  name: activity[:content][:system_changes][:properties][:waiting_event_names][0] )
    elsif activity[:subflow]
      transformed_objects << I18n.t('common_activities.system.subflow_ends')
    elsif activity[:loop_block]
      return
    else
      transformed_objects << I18n.t('common_activities.system.workflow_ends')
    end
  end

  def get_system_workflow_content (activity)
    rule_link = generate_link({ type: :rule, rule_type: activity[:actor][:type].to_i, id: activity[:content][:system_changes][:id], name: activity[:content][:system_changes][:name], workspace_id: activity.dig(:content, :system_changes, :workspace_id) })

    if  [Va::Config::PROBLEM_WORKFLOW, Va::Config::CHANGE_WORKFLOW, Va::Config::RELEASE_WORKFLOW, Va::Config::TASK_WORKFLOW].include?(activity[:actor][:type].to_i)
      content = I18n.t('common_activities.system.workflow',  rule_link: rule_link, automation: activity[:content][:system_changes][:properties][:current_event_name] )
    end
    content
  end

  def populate_notes_system_activity(transformed_objects, activity_object_changes, key)
    notes = activity_object_changes[key].map { |note| I18n.t('common_activities.system_changes.add_note',  to_emails: (I18n.t('common_activities.note.to_emails', to_emails: note[:to_emails].join(', ')) unless note[:to_emails].empty?) ) }
    transformed_objects << notes.to_sentence
  end

  def populate_department_system_activity(transformed_objects, activity_object_changes, key)
    transformed_objects << I18n.t("common_activities.#{msp_content(key)}",  content: generate_link({ type: key, id: activity_object_changes[key][:id], name: activity_object_changes[key][:name] }) )
  end

  def populate_category_system_activity(transformed_objects, activity_object_changes, key)
    transformed_objects << I18n.t("common_activities.#{key.to_s.remove("_name")}",
                                   content: custom_label(activity_object_changes[key]))
  end

  def populate_status_impact_system_activity(transformed_objects, activity_object_changes, key)
    transformed_objects << I18n.t("common_activities.#{key}_name",  content: key.eql?(:status) ? custom_label(activity_object_changes[key][:name]) : activity_object_changes[key][:name] )
  end

  def populate_subject_activity(transformed_data, activity, key)
    (transformed_data[:modified_fields] ||= []) << I18n.t('common_activities.custom_text_fields',  field_name: key.to_s.titleize ) if activity[:action].eql?('problem_update') || activity[:action].eql?('change_update')
  end

  def populate_department_activity(transformed_objects, activity_object_changes, content)
    # if department was destroyed from DB, id cannot be obtained for existing activities.
    department_link = activity_object_changes[:department_id]&.last.present? ? generate_link({ type: :department, id: activity_object_changes[:department_id].last, name: content }) : bold_tag(content)
    transformed_objects << I18n.t("common_activities.#{msp_content('department')}",  content: department_link )
  end

  def populate_requester_activity(transformed_objects, activity_object_changes, activity, content)
    transformed_objects << I18n.t('common_activities.requester', content: generate_link({ type: :user, id: activity_object_changes[:requester_id][1], name: content })) if activity[:action].eql?('problem_update') || activity[:action].eql?('change_update')
  end

  def populate_system_subscription_activity(transformed_objects, activity_object_changes, key, subscription_type = 'watcher')
    watcher_links = activity_object_changes[key].each_with_object([]) do |watcher, watcher_link|
      watcher_link.push(generate_link({
        type: :user,
        id: watcher[:id].to_i,
        name: watcher[:name]
      }))
    end.to_sentence
    transformed_objects << I18n.t("ticket_activities.#{subscription_type}_added", count: activity_object_changes[key].size, content: watcher_links)
  end

  def process_subflow_executions(workflow_activity, original_activity, nested_execution = false)
    subflow_changes_array = original_activity[:content][:system_changes][:subflow_changes]

    # Create a mapping of execution_id to subflow content
    execution_id_to_content = {}
    subflow_changes_array.each do |subflow_data|
      execution_id = subflow_data[:execution_id]

      subflow_activity = create_individual_subflow_activity(original_activity, subflow_data, workflow_activity)

      parsed_subflow_activity = if respond_to?(:parse_system_activity)
        parse_system_activity(subflow_activity)
      else
        system_changes(subflow_activity)
      end

      subflow_started_content = get_subflow_hyper_link(subflow_activity)
      parsed_subflow_activity[:sub_contents].prepend(subflow_started_content)

      # Store the parsed subflow content
      execution_id_to_content[execution_id] = parsed_subflow_activity[:sub_contents] || []
      workflow_activity[:sub_contents].pop if (workflow_activity[:sub_contents].last == WORKFLOW_ENDS) && subflow_data.dig(:meta, :approval_as_leaf)
    end

    return execution_id_to_content if nested_execution

    # Replace execution_ids in sub_contents with actual subflow content
    replace_execution_id_placeholders(workflow_activity, execution_id_to_content)
  end

  def process_loop_block_executions(workflow_activity, original_activity)
    subflow_changes = original_activity.dig(:content, :system_changes, :subflow_changes).present?
    loop_changes = original_activity.dig(:content, :system_changes, :loop_changes)
    pop_workflow_ends = original_activity.dig(:content, :system_changes, :pop_workflow_ends)

    all_meta_blank = loop_changes.all? do |loop_change|
      meta = loop_change[:loop_info][:meta]
      meta.blank? || (meta.respond_to?(:empty?) && meta.empty?)
    end

    execution_id_to_content = {}

    if all_meta_blank && subflow_changes
      subflow_content = process_subflow_executions(workflow_activity, original_activity, true)
      execution_id_to_content.merge!(subflow_content) if subflow_content.present?
    end

    # Create a mapping of execution_id to loop content
    hidden_event_response = {}
    loop_changes.each do |loop_data|
      execution_id = loop_data[:execution_id]
      loop_node_id = execution_id.split('_').first
      hidden_event_response[loop_node_id] ||= true if loop_data[:hidden_event_response] || loop_data.dig(:loop_info, :meta, :subflow, :hidden_event_response).present?

      current_iteration = loop_data[:loop_info][:current_iteration].to_i
      total_iteration = loop_data[:loop_info][:total_iteration].to_i
      max_iteration = total_iteration.zero? ? total_iteration : total_iteration - 1
      loop_meta_data = loop_data[:loop_info][:meta].deep_dup

      last_iteration = current_iteration.eql?(max_iteration)

      activity = create_individual_loop_activity(original_activity, loop_data, workflow_activity, last_iteration)

      parsed_loop_activity = if respond_to?(:parse_system_activity)
        parse_system_activity(activity)
      else
        system_changes(activity)
      end

      # Check if meta is present for this loop_data
      subflow_content = process_subflow_executions(parsed_loop_activity, activity, true) if loop_meta_data.present?
      execution_id_to_content.merge!(subflow_content) if subflow_content.present?

      iteration_init_content = loop_data[:hidden_event_response].blank? ? get_loop_iteration_content(activity) : loop_hidden_event_response_content(loop_data)
      parsed_loop_activity[:sub_contents].prepend(iteration_init_content)
      iteration_end_content = loop_data[:waiting_event_names].present? ? get_loop_iteration_waiting(activity, loop_data[:waiting_event_names]) : get_loop_iteration_ends(activity)

      if subflow_changes
        approval_as_leaf = loop_meta_data.dig(:subflow, :sf_approval_as_leaf)
        parsed_loop_activity[:sub_contents] << iteration_end_content unless approval_as_leaf || loop_meta_data.dig(:subflow, :waiting_event_names).present?
      else
        parsed_loop_activity[:sub_contents] << iteration_end_content
      end

      parsed_loop_activity[:sub_contents].prepend(get_loopblock_hyper_link(activity)) if loop_data[:loop_info][:iteration_start] && !hidden_event_response[loop_node_id] && loop_data[:hidden_event_response].nil?
      parsed_loop_activity[:sub_contents] << I18n.t('common_activities.system.loop_block.completed', node_label: activity.dig(:content, :system_changes, :loop_node_label)) if loop_data[:loop_info][:iteration_end] && !approval_as_leaf && !(loop_data[:waiting_event_names] || loop_meta_data&.dig(:subflow, :waiting_event_names).present?)

      pop_workflow_ends ||= true if loop_data[:waiting_event_names]
      execution_id_to_content[execution_id] = parsed_loop_activity[:sub_contents] || []
    end
    workflow_activity[:sub_contents].pop if workflow_activity[:sub_contents].last.eql?(WORKFLOW_ENDS) && pop_workflow_ends
    replace_execution_id_placeholders(workflow_activity, execution_id_to_content)
  end

  def iteration_not_completed?(loop_data)
    (loop_data.dig(:loop_info, :total_iteration).to_i - loop_data.dig(:loop_info, :current_iteration).to_i - 1) > 0
  end

  def loop_hidden_event_response_content(loop_data)
    "#{I18n.t('common_activities.system.loop_block.hidden_event_response', loop_label: loop_data.dig('loop_info', 'node_label'), iteration_count: loop_data.dig('loop_info', 'current_iteration'), automation: loop_data[:hidden_event_response])}"
  end

  def get_loop_iteration_content(activity)
    counter = activity.dig(:content, :system_changes, :current_iteration)
    "#{I18n.t('common_activities.system.loop_block.iteration.counter_initiated', counter: counter)}"
  end

  def get_loop_iteration_ends(activity)
    counter = activity.dig(:content, :system_changes, :current_iteration)
    "#{I18n.t('common_activities.system.loop_block.iteration.ends', counter: counter)}"
  end

  def get_loop_iteration_waiting(activity, waiting_event_name)
    counter = activity[:content][:system_changes][:current_iteration]
    I18n.t('common_activities.system.loop_block.iteration.waiting', counter: counter, name: waiting_event_name.join(","))
  end

  def create_individual_loop_activity(original_activity, loop_data, workflow_activity, last_iteration)
    loop_activity = original_activity.deep_dup
    loop_activity[:content][:system_changes][:changes] = loop_data[:changes]
    loop_activity[:content][:system_changes][:properties][:waiting_event_names] = loop_data[:waiting_event_names]
    loop_activity[:content][:system_changes][:properties][:meta] = loop_data[:loop_info][:meta]
    loop_activity[:hidden_event_response] = loop_data[:hidden_event_response]
    loop_activity[:content][:system_changes][:current_iteration] = loop_data[:loop_info][:current_iteration]
    loop_activity[:content][:system_changes][:total_iteration] = loop_data[:loop_info][:total_iteration]
    loop_activity[:content][:system_changes][:loop_node_label] = loop_data[:loop_info][:node_label]
    loop_activity[:content][:system_changes].delete(:loop_changes)
    loop_activity[:content].delete(:changes)
    loop_activity[:loop_block_end] = last_iteration
    loop_activity[:loop_block] = true
    loop_activity.with_indifferent_access
  end

  def create_individual_subflow_activity(original_activity, subflow_data, workflow_activity)
    subflow_activity = original_activity.deep_dup
    subflow_activity[:content][:system_changes][:changes] = subflow_data[:changes]
    subflow_activity[:content][:system_changes][:properties][:waiting_event_names] = subflow_data[:waiting_event_names]
    workflow_activity[:sub_contents].pop if workflow_activity[:sub_contents].last == '<b>Workflow Ends</b>' && subflow_data[:waiting_event_names]
    subflow_activity[:hidden_event_response] = subflow_data[:hidden_event_response]
    subflow_activity[:content][:system_changes][:id] = subflow_data[:subflow_info][:workflow_id]
    subflow_activity[:content][:system_changes][:name] = subflow_data[:subflow_info][:workflow_name]
    subflow_activity[:content][:system_changes][:workspace_id] = subflow_data[:subflow_info][:workspace_id]
    subflow_activity[:content][:system_changes].delete(:subflow_changes)
    subflow_activity[:content].delete(:changes)
    subflow_activity[:subflow] = true
    subflow_activity.with_indifferent_access
  end

  def replace_execution_id_placeholders(workflow_activity, execution_id_to_content)
    return unless workflow_activity[:sub_contents]

    sub_contents = workflow_activity[:sub_contents]
    workflow_end = false
    if sub_contents.last == WORKFLOW_ENDS
      sub_contents.pop
      workflow_end = true
    end

    to_delete = []
    to_insert = []

    sub_contents.each do |content|
      next unless content.is_a?(Hash)
      execution_id = content.keys.first.to_s
      to_delete << content
      # Recursively replace any execution_id placeholders in the value before inserting
      replaced_value = deep_replace_execution_id_placeholders(execution_id_to_content[execution_id], execution_id_to_content)
      to_insert << [content.values.first, replaced_value]
    end

    to_delete.each { |i| sub_contents.delete(i) }
    to_insert_sorted = to_insert.sort_by { |idx, _| idx }
    to_insert_sorted.each do |record|
      sub_contents.insert(record[0], record[1])
    end
    sub_contents.compact!
    sub_contents.flatten!
    sub_contents.push(WORKFLOW_ENDS) if workflow_end && !sub_contents.last.include?('waiting for another event')
  end

  # Helper for deep recursive replacement
  def deep_replace_execution_id_placeholders(obj, execution_id_to_content)
    to_delete = []
    to_insert = []
    idx = 0
    while idx < obj.length
      content = obj[idx]
      if content.is_a?(Hash)
        execution_id = content.keys.first.to_s
        to_delete << content
        to_insert << [idx, execution_id_to_content[execution_id]]
      end
      idx += 1
    end
    to_delete.each { |i| obj.delete(i) }
    to_insert.each do |i, items|
      obj.insert(i, items)
    end
    obj.flatten!
    obj.compact
  end

  def get_subflow_hyper_link(activity)
    rule_link = generate_link({
      type: :rule,
      rule_type: activity[:actor][:type].to_i,
      id: activity[:content][:system_changes][:id],
      name: activity[:content][:system_changes][:name],
      workspace_id: activity.dig(:content, :system_changes, :workspace_id)
    })
    activity[:hidden_event_response] ? "#{I18n.t('common_activities.system.subflow_hidden_event', rule_link: rule_link, automation: activity[:hidden_event_response])}" : "#{I18n.t('common_activities.system.subflow', rule_link: rule_link)}"
  end

  def get_loopblock_hyper_link(activity)
    "#{I18n.t('common_activities.system.loop_block.initiated', node_label: activity.dig(:content, :system_changes, :loop_node_label))}"
  end

  def populate_subscription_activity(transformed_objects, activity_object_changes, key, subscription_type = 'watcher')
    watcher_links = []
    if activity_object_changes[key].key?(:added)
      activity_object_changes[key][:added].each do |watcher|
        watcher_links << bold_tag(watcher[:name]) and next if watcher[:id].to_i == -1
        watcher_links << generate_link({
          type: :user,
          name: watcher[:name],
          id: watcher[:id]
        })
      end
      transformed_objects << I18n.t("ticket_activities.#{subscription_type}_added", count: watcher_links.size, content: watcher_links.to_sentence)
    else
      activity_object_changes[key][:removed].each do |watcher|
        watcher_links << bold_tag(watcher[:name]) and next if watcher[:id].to_i == -1
        watcher_links << generate_link({
          type: :user,
          name: watcher[:name],
          id: watcher[:id]
        })
      end
      transformed_objects << I18n.t("ticket_activities.#{subscription_type}_removed", count: watcher_links.size, content: watcher_links.to_sentence)
    end
  end

  def populate_attachment_activity(attachment_changes)
    file_name = CGI.escapeHTML(attachment_changes.dig(:added, :name) || attachment_changes.dig(:removed, :name))
    if attachment_changes.key?(:removed)
      field_label = attachment_changes[:field_label]
      return I18n.t('ticket_activities.attachment_removed_from_field', content: bold_tag(file_name), field_label: field_label) if field_label.present?

      return I18n.t('ticket_activities.attachment_removed', content: bold_tag(file_name))
    end
    attachment_link = generate_link({
      type: :attachment,
      name: file_name,
      id: attachment_changes[:added]['id'],
      url: attachment_changes[:added]['url']
    })
    I18n.t('ticket_activities.attachment_added', content: attachment_link)
  end

  def populate_devops_activity(transformed_objects, activity_object_changes, key)
    entity_type = activity_object_changes[key].keys.first
    item_links = activity_object_changes[key][entity_type].each_with_object([]) do |item, arr|
      arr << generate_link({ type: key, id: item[:id], url: item[:url] })
    end
    transformed_objects << I18n.t("common_activities.#{key}.#{entity_type}",  items: item_links.to_sentence )
  end

  def custom_label(field_label, is_string = true)
    is_string ? CustomTranslate.label(field_label) : field_label
  end

  def transform_date_value(field_data)
    return field_data[:value] unless %w(custom_date custom_date_time).include?(field_data[:field_type])
    return NONE if field_data[:value].blank?
    options = {include_year: true}
    field_data[:field_type].eql?('custom_date') ? formated_date(field_data[:value].to_date, options.merge!({format: :short_day_with_week})) : formated_date(Time.zone.parse(field_data[:value]), options) rescue NONE
  end

  def transform_exp_activities(exp_data)
    contents = []
    exp_data.each do |value|
      status = value[:status] ? 'success' : 'failure'
      contents.push(I18n.t("ticket_activities.system.expression_#{status}", node_name: value[:node_name]))
    end
    contents
  end

  def transform_update_approval_chain_config(data)
    if data[:modified]
      config_type_name = ::Approval::Record::Base::APPROVAL_TYPE_KEY_BY_ID[data[:config_type].to_i].to_s
      i18n_config_type = I18n.t("js_translations.workflows.approval_chain_rules.#{config_type_name}")
      msg = I18n.t('common_activities.system.update_approval_chain_config.success', config_name: i18n_config_type)
    else
      msg = I18n.t('common_activities.system.update_approval_chain_config.failed')
    end
    msg
  end

  def subflow_or_loop_content?(key)
    subflow_content?(key) || loop_block_content?(key)
  end

  def subflow_content?(key)
    Account.current.er_subflows? && Workflow::WORKFLOW_CONSTANTS[:subflow].include?(key.to_s.to_i)
  end

  def loop_block_content?(key)
    Account.current.er_wf_loop_node? && Workflow::WORKFLOW_CONSTANTS[:loop_block].include?(key.to_s.split('_')[0].to_s.to_i)
  end
end
