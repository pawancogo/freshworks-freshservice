require "securerandom"

module WorkflowsHelper
	def create_workflow(params = {})
    	default_name = "created by #{Faker::Name.name} #{SecureRandom.hex(4)}"
    	workflow = FactoryBot.build(:workflow, account_id: params[:account_id], name: params[:name] || default_name, description: Faker::Lorem.sentence(word_count: 2), module_id: params[:module_id],
    								additional_config: params[:additional_config] || {})
      workflow[:parent_id] = params[:parent_id] || nil
      workflow[:workflow_type] = params[:workflow_type]
      workflow[:workspace_id] = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      workflow[:status] = params[:status] if params[:status]
    	workflow.save(validate: false)
    	workflow
  	end

  	def update_workflow(workflow, params)
  		event_label = params[:event_label] || Faker::Lorem.sentence(word_count: 1)
  		node_label = params[:node_label] || Faker::Lorem.sentence(word_count: 1)
  		target = params[:target] || "ticket"
  		workflow.reload
      data = {}
      data[:performer] = { type: params[:performer] } if params[:performer].present?
      data[:events] = [params[:event]] if params[:event].present?
  		event = workflow.events.build({wf_node: 1, label: event_label, data: data, flow: {1 => 40001}})
  		event.save
  		workflow.reload
  		node = event.nodes.build({label: node_label, wf_node: 40001, data: {"target": target, "actions":[params[:action]]}})
  		node.save
  		workflow.reload
  		workflow.position = 1
      workflow.parent_id = params[:parent_id] if params[:parent_id].present?
  		workflow.status = Workflow::STATES[:active]
      task_parent_id = workflow.additional_config[:task_parent_id]
      workflow.additional_config = {1 => {c:"1", r:"1"}, 40001 => {c: "2", r: "1"}}
      workflow.additional_config[:task_parent_id] = task_parent_id if task_parent_id
      workflow[:workspace_id] = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
  		workflow.save
  		workflow.main_event.workflow_activate_dependencies
  		workflow.reload
  	end

  	def enqueue_workflow(event, mod_id, user_id, mod_class)
		Workflow::ProcessExecution.perform_async({
			current_events: event,
			mod_id: mod_id,
			user_id: user_id,
			mod_class: mod_class,
			acts_as_tenant: true,
			account_id: Account.current.id,
			portal_id: Portal.current&.id
		})
	end

  def create_workflow_base(args)
    workflow = Workflow::WfBase.seed(:account_id, :name) do |s|
      s.account_id = @account.id
      s.name = args[:name]
      s.description = args[:description]
      s.status = args[:status]
      s.position = args[:position]
      s.module_id = args[:module_id]
      s.additional_config = args[:additional_config]
      s.workspace_id = args[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      s.workflow_type = args[:workflow_type]
      s.parent_id = args[:parent_id] if args[:parent_id].present?
    end
    workflow.reload
    workflow
  end

  def create_workflow_with_description(args)
    workflow = Workflow::WfBase.seed(:account_id, :name, :description) do |s|
      s.account_id = @account.id
      s.name = args[:name]
      s.description = args[:description]
      s.status = args[:status]
      s.position = args[:position]
      s.module_id = args[:module_id]
      s.additional_config = args[:additional_config]
      s.workspace_id = args[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      s.workflow_type = args[:workflow_type]
    end
    workflow.reload
    workflow
  end

  def create_event(args, workflow_id)
    workflow_event = Workflow::WorkflowEvent.seed do |s|
      s.account_id = @account.id
      s.workflow_id = workflow_id
      s.wf_node = args[:wf_node]
      s.data = args[:data]
      s.flow = args[:flow]
      s.label = args[:label]
      s.additional_config = args[:additional_config]
      s.workspace_id = args[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    end
    workflow_event.reload
    workflow_event
  end

  def create_node(args, event_id)
    workflow_node = Workflow::WorkflowNode.seed do |s|
      s.account_id = @account.id
      s.wf_event_id = event_id
      s.label = args[:label]
      s.wf_node = args[:wf_node]
      s.data = args[:data]
      s.additional_config = args[:additional_config]
    end
    workflow_node.reload
    workflow_node
  end

  def create_consolidated_workflow(workflow)
	ActsAsTenant.current_tenant = Account.current
  	w = nil
    ActiveRecord::Base.transaction do
      events = workflow.delete :events
      w = create_workflow_base(workflow)
      events.each do |event|
        nodes = event.delete :nodes
        e = create_event(event, w.id)
        nodes.each do |node|
          create_node(node, e.id)
        end
      end
      if workflow[:status] == Workflow::STATES[:active] or workflow[:status] == Workflow::STATES[:inactive]
        w.status = workflow[:status]
        w.save
      end
    end
    w
  end

  def create_consolidated_subflow(subflow)
    ActsAsTenant.current_tenant = Account.current
    w = nil
    ActiveRecord::Base.transaction do
      subflow_defs = subflow.delete :subflow_defs
      w = create_workflow_base(subflow)
      subflow_defs.each do |subflow_def|
        nodes = subflow_def.delete :nodes
        s = create_subflow_def(subflow_def, w.id)
        nodes.each do |node|
          create_subflow_node(node, s.id)
        end
      end
      events = subflow.delete :events
      events.each do |event|
        nodes = event.delete :nodes
        e = create_event(event, w.id)
        nodes.each do |node|
          create_node(node, e.id)
        end
      end
    end
    w
  end

  def create_subflow_node(args, subflow_def_id)
    subflow_def = Workflow::SubflowDef.find_by(id: subflow_def_id)
    workflow_node = Workflow::WorkflowNode.seed do |s|
      s.account_id = @account.id
      s.subflow_def_id = subflow_def_id
      s.workflow_id = subflow_def.workflow_id if subflow_def&.workflow_id.present?
      s.label = args[:label]
      s.wf_node = args[:wf_node]
      s.data = args[:data]
      s.additional_config = args[:additional_config]
    end
    workflow_node.reload
    workflow_node
  end

  def create_subflow_def(args, workflow_id)
    subflow_def = Workflow::SubflowDef.seed do |s|
      s.account_id = @account.id
      s.workflow_id = workflow_id
      s.wf_node = args[:wf_node]
      s.input_data = args[:input_data] || {}
      s.output_data = args[:output_data] || {}
      s.loop_data = args[:loop_data] || {}
      s.flow = args[:flow]
      s.additional_config = args[:additional_config] || {}
    end
    subflow_def.reload
    subflow_def
  end

  def configure_subflow_node(event, subflow, wf_node = Workflow::WORKFLOW_CONSTANTS[:subflow].begin) # takes parent workflow's event and subflow
    # update event's flow to add subflow node
    event.flow[event.flow.keys.last] = wf_node
    event.save!

    # create subflow node
    node = event.nodes.build(wf_node: wf_node)
    node.workflow_id = event.workflow_id
    node.data = { mappings: [] }
    node.label = subflow.name
    node.additional_config = {}
    node.save!

    # create node mapping
    node.build_node_mapping(subflow_id: subflow.id)
    node.save!
    event.workflow.reload
  end

  def configure_loop_node(event, loop_workflow, wf_node = Workflow::SubflowDef::TYPES[:for_loop])
    # update event's flow to add loop node
    event.flow[event.flow.keys.last] = wf_node
    event.save!

    # create loop node in parent workflow
    node = event.nodes.build(wf_node: wf_node)
    node.workflow_id = event.workflow_id
    node.data = {}
    node.label = loop_workflow.name
    node.additional_config = {}
    node.save!

    # create node mapping so loop block is linked to parent
    node.build_node_mapping(subflow_id: loop_workflow.id)
    node.save!
    event.workflow.reload
  end

  def reader_hash(wf_node, match_option, evaluate_on, label, field_name, operator, value, evaluate_type = nil, label_id = nil, parent_value = nil, field_lookup_type = nil)
    filter = { wf_node: wf_node, data: { match_option => [{ name: field_name, operator: operator, value: value, lookup_type: field_lookup_type }.compact], evaluate_on: evaluate_on , order_by: 'ASC', sort_by: 'created_at', evaluate_type: evaluate_type, label_id: label_id }, label: label }
    filter[:data][match_option][0][:parent_value] = parent_value if parent_value
    filter
  end

  def filter_hash(wf_node, match_option, evaluate_on, field_name, operator, value, label, field_type = nil, getter = nil, parent_type = nil, additional_params = {})
    filter = { wf_node: wf_node, data: { match_option => [{ evaluate_on: evaluate_on, name: field_name, operator: operator, value: value }.merge(additional_params)] }, label: label }
    if(parent_type == 'parser')
      filter[:data][match_option][0][:parent_type] = parent_type
      filter[:data][match_option][0][:parent_value] = evaluate_on
    end
    filter[:data][match_option][0][:getter] = getter if getter
    filter[:data][match_option][0][:field_type] = field_type if field_type
    filter
  end

  def filter_exp_hash(wf_node, match_option, output_type, label, exp_body)
     { wf_node: wf_node, data: { match_option => { output_type: output_type, exp_body: exp_body } }, label: label }
  end

  def action_hash(wf_node, target, label, field_name, value, field_type = nil, setter = nil, parent_type = nil, parent_value = nil)
    action = { wf_node: wf_node, data: {target: target, actions: [{name: field_name, value: value}]}, label: label }
    if(parent_type == 'parser' || parent_type == 'expression' || parent_type == 'reader')
      action[:data][:actions][0][:parent_type] = parent_type
      action[:data][:actions][0][:parent_value] = parent_value
      action[:data][:actions][0][:field_type] = field_type
    end
    action[:data][:actions][0][:parent_value] = parent_value if parent_value
    action[:data][:actions][0][:field_type] = field_type if field_type
    action[:data][:actions][0][:setter] = setter if setter
    action
  end

  def parser_hash(wf_node, source, label, label_id, output_data = nil)
   { wf_node: wf_node, data: {source: source, json_payload: source, label_id: label_id, output_data: output_data }, label: label}
  end

  def webrequest_hash(wf_node, request_type, url, osr_config, label, label_id)
   { wf_node: wf_node, data: { request_type: request_type, url: url, osr_config: osr_config, authentication: { auth_type: 3 }, headers: {}, label_id: label_id }, label: label}
  end

  def expression_hash(wf_node, output_type, label, label_id, exp)
   { wf_node: wf_node, data: { output_type: output_type, exp_body: exp, label_id: label_id }, label: label}
  end

  def delete_task_schedules_url_pattern
    /scheduler-staging.freshworksapi.com/
  end

  def nested_json_response
   begin
     response = Faraday.get("http://dummy.restapiexample.com/api/v1/employees")
     return response.body if response.status.between?(200, 300) && JSON.parse(response.body)
     json_response_body
   rescue => e
    Rails.logger.info("#{e.inspect}")
    return json_response_body
   end
  end

  def json_response_body
    { helpdesk_ticket: { subject: '[{{ticket.subject}}, {{ticket.status}} ]', status: 1, sample_hash: { description: '{{ticket.description_html | sanitize_html}}' }, sample_array: ['{{ticket.status}}', { description: '{{ticket.description | sanitize_html}}' }]}}.to_json
  end

  def construct_system_changes_args(mod, workflow, event, changes)
    {
      automation: {type: mod.workflow_owner},
      rule: {
        id: workflow.id,
        name: workflow.transformed_name,
        workspace_id: workflow.workspace_id,
        properties: {
          current_event_name: event.label,
        },
        changes: changes
      }
    }
  end

  def configure_subflow_io_mappings(subflow_def, subflow_node, configurations)
    subflow_def.input_data = configurations.map do |config|
      {
        key: config[:key],
        label: config[:label] || config[:key].to_s.humanize,
        type: config[:type]
      }
    end

    subflow_def.output_data = configurations.map do |config|
      {
        key: config[:key],
        label: config[:label] || config[:key].to_s.humanize,
        type: config[:type],
        value: config[:output_value]
      }
    end

    subflow_def.save!

    subflow_node.data = {
      'label_id' => '1',
      'mappings' => configurations.map do |config|
        {
          'key' => config[:key],
          'label' => config[:label] || config[:key].to_s.humanize,
          'value' => config[:mapping_value]
        }
      end
    }

    subflow_node.data.deep_symbolize_keys!
    subflow_node.save!
  end
end
