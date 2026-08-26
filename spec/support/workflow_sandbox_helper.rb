# frozen_string_literal: true

require "#{Rails.root}/spec/support/workflows_helper.rb"
module WorkflowSandboxHelper
  include WorkflowsHelper
  include Catalog::ItemHelper

  ACTIONS = [:deleted, :modified, :added]

  def wfbase_data
    wfbase_data = {"workflow/wf_base": {deleted: {}, modified: {}, added: {}}, "workflow/workflow_event": {added: {}}, "workflow/workflow_node": {added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_wfbase_data")
      if data.empty?
        wfbase_data[:"workflow/wf_base"].delete(action)
      else
        wfbase_data[:"workflow/wf_base"][action] = data
        wfbase_data[:"workflow/workflow_event"][action].merge!(@workflow_event_data) if action == :added
        wfbase_data[:"workflow/workflow_node"][action].merge!(@workflow_node_data) if action == :added
      end
    end
    wfbase_data
  end

  def wfbase_conflict_hash
    workflow = Account.current.workflows.last
    return ["parent,workflow/wf_base,#{workflow.id},name"]
  end

  def wfbase_conflict_data
    workflow = Account.current.workflows.last
    return unless workflow
    workflow.update({name: Faker::Name.name})
    workflow.save(validate: false)
  end

  def wfbase_sync_error_data
    workflows = Account.current.workflows.order(created_at: :asc).limit(2)
    workflows.each do |workflow|
      workflow.status = Workflow::STATES[:archive]
      workflow.save
      workflow_child = create_workflow({account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
      params = {event_label: 'priority is changed', node_label: 'Set urgency as high', parent_id: workflow.id, event: {"name":'priority', "from":TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], "to":TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]}, action: {"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}}
      update_workflow(workflow_child, params)
    end
  end

  def wfbase_sync_error_hash
    conflict_data = {production: [], sandbox: []}
    workflow_ids = Account.current.workflows.order(created_at: :desc).limit(2).ids
    conflict_data[:production] << "parent, workflow/wf_base, #{workflow_ids.first}, sync_error"
    conflict_data[:sandbox] << "parent, workflow/wf_base, #{workflow_ids.last}, sync_error"
    conflict_data
  end

  # rubocop:disable Metrics/MethodLength
  # rubocop:disable Metrics/AbcSize
  def added_wfbase_data
    wfbase_data = {}
    @workflow_event_data = {}
    @workflow_node_data = {}
    3.times do
      workflow = create_workflow({account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
      params = {event_label: 'priority is changed', node_label: 'Set urgency as high', event: {"name":'priority', "from":TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], "to":TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]}, action: {"name": 'urgency', "value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}}
      update_workflow(workflow, params)
      wfbase_data.merge!({"#{workflow.id}.txt": Hash[workflow.attributes.except('account_id', 'created_at', 'updated_at')]})
      event = workflow.events.last
      @workflow_event_data.merge!({"#{workflow.id}_#{event.id}.txt": Hash[event.attributes.except('account_id', 'created_at', 'updated_at')]})
      node = workflow.nodes.last
      @workflow_node_data.merge!({"#{workflow.id}_#{node.id}.txt": Hash[node.attributes.except('account_id', 'created_at', 'updated_at')]})
    end
    wfbase_data = add_workflow_with_send_email_to(wfbase_data)
    wfbase_data
  end

  def add_workflow_with_send_email_to(wfbase_data)
    category = create_service_category
    item = create_service_item_with_agent_lookup_fields(category.id)
    email_to_value = {}
    email_to_value['user'] = [Account.current.users.last.id&.to_s]
    email_to_value['rg_list'] = []
    email_to_value['sr_lookup_fields'] = { item.id.to_s => [{ 'name' => item.name, 'value' => item.fields.first.name }] }
    workflow = create_workflow({account_id: Account.current.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
    params = {event_label: 'ticket is updated', node_label: 'Send Email to', event: { "name":'ticket_action', "value":'update' }, action: {"name":'send_email_to', "email_to": email_to_value, "email_subject":'', "email_body":'<p>test</p>\n'},
             condition: { "name":'requested_catalog_items', "operator":'includes_any', "value": item.id.to_s, "subconditions": { item.id.to_s => [ { name: item.fields.first.name, operator: 'includes', value:'12', field_type: 'custom_lookup_bigint', getter: 'multi_select_field', data_source: 'all_users' } ] } }}
    update_workflow(workflow, params)
    wfbase_data.merge!({"#{workflow.id}.txt": Hash[workflow.attributes.except('account_id', 'created_at', 'updated_at')]})
    event = workflow.events.last
    @workflow_event_data.merge!({"#{workflow.id}_#{event.id}.txt": Hash[event.attributes.except('account_id', 'created_at', 'updated_at')]})
    node = workflow.nodes.last
    @workflow_node_data.merge!({"#{workflow.id}_#{node.id}.txt": Hash[node.attributes.except('account_id', 'created_at', 'updated_at')]})
    wfbase_data
  end

  def modified_wfbase_data
    workflow = Account.current.workflows.last
    return {} unless workflow
    old_value = workflow.name
    workflow.update({name: Faker::Name.name})
    workflow.save(validate: false)
    workflow.save(validate: false) ? {"#{workflow.id}.txt": {name: [old_value , workflow.name]}} : {}
  end

  def deleted_wfbase_data
    workflow = Account.current.workflows.last
    return {} unless workflow
    deleted_data = {"#{workflow.id}.txt": Hash[workflow.attributes.except('account_id', 'created_at', 'updated_at')]}
    workflow.destroy ? deleted_data : {}
  end
end
