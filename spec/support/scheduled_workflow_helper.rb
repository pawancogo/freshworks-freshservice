# frozen_string_literal: true

module ScheduledWorkflowHelper
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Cmdb::CmdbTestHelper

  def data_condition_priority_medium(target)
    data = { 'evaluate_on': target, 'name': 'priority', 'operator': 'is', 'value': '2' }
    data.update({ field_type: 'custom_number', getter: 'custom_field' }) if target == 'asset'
    data
  end

  def data_action_priority_high(target)
    data = { name: 'priority', value: '3' }
    data.update({ field_type: 'custom_number', setter: 'custom_field' }) if target == 'asset'
    data
  end

  def data_condition_status_medium(target)
    data = { 'evaluate_on': target, 'name': 'status', 'operator': 'is', 'value': '2' }
    data.update({ field_type: 'custom_text', getter: 'custom_field' }) if target == 'asset'
    data
  end

  def condition_priority_medium(target)
    { label: 'Priority Medium', wf_node: 20001, data: { all: [data_condition_priority_medium(target)] } }
  end

  def action_set_priority_high(target)
    data = data_action_priority_high(target)
    { label: 'Set Priority as High', wf_node: 40001, data: { target: target, actions: [data] } }
  end

  def action_set_priority_urgent(target)
    { label: 'Set Priority as Urgent', wf_node: 40002, data: { target: target, actions: [{ name: 'priority', value: '4' }] } }
  end

  def action_set_priority_reader(target)
    data_reader = { 'name': 'add_note', 'body_html_add_note1': '<p><br></p>{{R1.text}}\r\n', 'identity': 'add_note1' }
    data_reader_asset = { 'name': 'status', 'value': 'text', 'parent_type': 'reader', 'parent_value': '60001', 'multilevel_key': 'R1', 'multilevel_label': 'R1.text', 'field_type': 'custom_text', 'setter': 'custom_field' }
    actions = [data_action_priority_high(target)]
    actions << ((target == 'asset') ? data_reader_asset : data_reader)
    { label: 'Set Priority as High', wf_node: 40001, data: { target: target, actions: actions } }
  end

  def read_business_object(business_object_id)
    { label: 'Read from co1', wf_node: 60001, data: { 'all': [{ 'name': 'text', 'operator': 'is', 'value': 'hello' }], 'evaluate_on': business_object_id, 'order_by': 'DESC', 'sort_by': 'bo_updated_at', 'evaluate_type': 'custom_objects', 'label_id': '1', 'meta_data': {}, 'sr_meta_data': {} } }
  end

  def condition_title_task(title)
    { label: 'Condition task title', wf_node: 20001, data: { all: [{ 'evaluate_on': 'task', 'name': 'title', 'parent_value': '', 'multilevel_key': 'Task Fields', 'multilevel_label': 'Task Fields.Title', 'operator': 'is', 'value': title }] } }
  end

  def get_applicationuser_condition_node_data(application_id)
    [
      { evaluate_on: 'application', name: 'software_name', parent_value: '', multilevel_key: 'Software Fields', multilevel_label: 'Software Fields.Software Name', operator: :includes_any, value: ["#{application_id}"], getter: :application_field },
      { evaluate_on: 'application_user', name: 'user_name', parent_value: '', multilevel_key: 'Software User Fields', multilevel_label: 'Software User Fields.User Name', operator: :is, value: 'Support' }
    ]
  end

  def get_schedule_workflow_hash(workspace_id, module_id, target = 'ticket', args = {})
    additional_config = {}
    additional_config[:asset_type_id] = args[:ci_type_id] if args[:ci_type_id].present?
    additional_config.update({ 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } })
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: additional_config,
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'test',
                 nodes: [
                   condition_priority_medium(target),
                   action_set_priority_high(target)
                 ]
               }]
    }
  end

  def get_schedule_workflow_applicationuser_hash(workspace_id, application_id, args = {})
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: 8, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      events: [{
                 wf_node: 1, data: { schedule_data: { timezone: 'Chennai', type: 10001, hour: 0, minute: 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'test',
                 nodes: [
                   { wf_node: 20001, label: 'test', data: { all: get_applicationuser_condition_node_data(application_id) } },
                   { wf_node: 40001, label: 'send email to', data: { target: 'application_user', actions: [{ name: 'send_email_to', email_to: { user: ['-14'] }, email_from: '1', email_subject: 'Usage Low Notification', email_body: 'Usage is low, Account will be suspended soon.' }] } }
                 ]
               }]
    }
  end

  def get_schedule_workflow_task_ticket_hash(workspace_id, module_id, args = {})
    title = args.fetch(:title) { Faker::Name.name }
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { task_parent_id: 1, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'test',
                 nodes: [
                   condition_title_task(title),
                   action_set_priority_high('parent_ticket')
                 ]
               }]
    }
  end

  def get_schedule_workflow_task_hash(workspace_id, module_id, args = {})
    title = args.fetch(:title) { Faker::Name.name }
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { task_parent_id: 1, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'test',
                 nodes: [
                   condition_title_task(title),
                   { 'label': 'Set status as completed ', 'wf_node': 40001, 'data': { 'target': 'task', 'actions': [{ 'name': 'status', 'value': '3' }], 'has_edit_access': true } }]
               }]
    }
  end

  def get_schedule_workflow_without_main_event_hash(workspace_id, module_id, target = 'ticket')
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'test',
                 nodes: [
                   action_set_priority_high(target)
                 ]
               }]
    }
  end

  def get_schedule_workflow_with_reader_hash(workspace_id, business_object_id, module_id, target = 'ticket', args = {})
    additional_config = {}
    additional_config[:asset_type_id] = args[:ci_type_id] if args[:ci_type_id].present?
    additional_config.update({ 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } })
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: additional_config,
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 60001 }, 60001 => 40001 }, label: 'test',
                 nodes: [condition_priority_medium(target),
                         read_business_object(business_object_id),
                         action_set_priority_reader(target)
                 ]
               }]
    }
  end

  def get_schedule_workflow_with_reader_task_ticket_hash(workspace_id, business_object_id, module_id, target = 'ticket', args = {})
    title = args.fetch(:title) { Faker::Name.name }
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { task_parent_id: 1, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 60001 }, 60001 => 40001 }, label: 'test',
                 nodes: [
                   condition_title_task(title),
                   read_business_object(business_object_id),
                   action_set_priority_reader('parent_ticket')
                 ]
               }]
    }
  end

  def get_schedule_workflow_with_reader_appuser_hash(workspace_id, business_object_id, application_id, args = {})
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST[:applicationuser], additional_config: { task_parent_id: 1, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 60001 }, 60001 => 40001 }, label: 'test',
                 nodes: [
                   { wf_node: 20001, label: 'test', data: { all: get_applicationuser_condition_node_data(application_id) } },
                   read_business_object(business_object_id),
                   { wf_node: 40001, label: 'send email to', data: { target: 'application_user', actions: [{ name: 'send_email_to', email_to: { user: ['-14'] }, email_from: '1', email_subject: 'Subject- {{R1.text}}', email_body: 'Usage is low, Account will be suspended soon.' }] } },
                 ]
               }]
    }
  end

  def get_schedule_workflow_with_web_request_hash(workspace_id, module_id, target = 'ticket')
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 55001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [
        {
          wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
          workspace_id: workspace_id,
          flow: { 1 => 20001, 20001 => { 1 => 40001 }, 40001 => 55001, 55001 => 2 }, label: 'test',
          nodes: [condition_priority_medium(target),
                  action_set_priority_high(target),
                  { label: 'Fetch users', wf_node: 55001, data: { request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' } }]
        },
        {
          wf_node: 2, label: 'Web Request Response', data: { performer: { type: '3' }, events: [] }, flow: { 2 => 40002 }, additional_config: { visible: 0, type: 3 },
          nodes: [
            action_set_priority_urgent(target)
          ]
        }
      ]
    }
  end

  def get_schedule_workflow_with_expression_web_request_hash(workspace_id, module_id, target = 'ticket')
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 55001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [
        {
          wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
          workspace_id: workspace_id,
          flow: { 1 => 20001, 20001 => { 1 => 65001 }, 65001 => 55001, 55001 => 2 }, label: 'test',
          nodes: [condition_priority_medium(target),
                  { label: 'max1', wf_node: 65001, data: { 'output_type': '2', 'eval_version': '2', 'exp_body': 'max(10,20)', 'title': 'max1', 'label_id': '1' } },
                  { label: 'Fetch users', wf_node: 55001, data: { request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' } }]
        },
        {
          wf_node: 2, label: 'Web Request Response', data: { performer: { type: '3' }, events: [] }, flow: { 2 => 40001 }, additional_config: { visible: 0, type: 3 },
          nodes: [{ label: 'Set Priority as High', wf_node: 40001, data: { target: target, actions: [{ name: 'priority', value: '3' }, { 'name': 'add_note', 'body_html_add_note1': '###<p>{{E1.result}}</p>###', 'identity': 'add_note1' }] } }]
        }
      ]
    }

  end

  def get_schedule_workflow_with_multi_web_request_hash(workspace_id, module_id, target = 'ticket')
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 55001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' }, 55002 => { c: '5', r: '1' }, 40002 => { c: '6', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [
        {
          wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
          workspace_id: workspace_id,
          flow: { 1 => 20001, 20001 => { 1 => 55001 }, 55001 => 2 }, label: 'test',
          nodes: [condition_priority_medium(target),
                  { label: 'Fetch users', wf_node: 55001, data: { request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' } }]
        },
        {
          wf_node: 2, label: 'Web Request Response', data: { performer: { type: '3' }, events: [] }, flow: { 2 => 40001, 40001 => 55002, 55002 => 3 }, additional_config: { visible: 0, type: 3 },
          nodes: [action_set_priority_high(target),
                  { label: 'Fetch users', wf_node: 55002, data: { request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' } }]
        },
        {
          wf_node: 3, label: 'Web Request Response2', data: { performer: { type: '3' }, events: [] }, flow: { 3 => 40002 }, additional_config: { visible: 0, type: 3 },
          nodes: [
            action_set_priority_urgent(target)
          ]
        }
      ]
    }
  end

  def get_schedule_workflow_combination_filter_hash(workspace_id, module_id, target = 'ticket', args = {})
    requester_name = args.fetch(:requester_name) { Faker::Name.name }
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'test',
                 nodes: [
                   { 'label': 'Priority is medium', 'wf_node': 20001, 'data': { 'all': [{ 'evaluate_on': target, 'name': 'priority', 'parent_value': '', 'multilevel_key': 'Ticket Fields', 'multilevel_label': 'Ticket Fields.Priority', 'operator': 'is', 'value': '2' }, { 'evaluate_on': 'requester', 'name': 'name', 'parent_value': '', 'multilevel_key': 'Requester Fields', 'multilevel_label': 'Requester Fields.Requester Name', 'operator': 'is', 'value': requester_name }], 'has_edit_access': true } },
                   action_set_priority_high(target)
                 ]
               }]
    }
  end

  def get_schedule_workflow_multiple_filter_hash(workspace_id, module_id, target = 'ticket', args = {})
    additional_config = {}
    additional_config[:asset_type_id] = args[:ci_type_id] if args[:ci_type_id].present?
    additional_config.update({ 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } })
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: additional_config,
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'test',
                 nodes: [
                   { 'label': 'Priority is medium', 'wf_node': 20001, 'data': { 'all': [data_condition_priority_medium(target), data_condition_status_medium(target)] } },
                   action_set_priority_high(target)
                 ]
               }]
    }
  end

  def get_schedule_workflow_multiple_filter_task_ticket_hash(workspace_id, module_id, target = 'ticket', args = {})
    title = args.fetch(:title) { Faker::Name.name }
    {
      name: Faker::Name.name, description: 'testing',
      status: Workflow::STATES[:active], position: 1, module_id: module_id, additional_config: { task_parent_id: 1, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      workflow_type: Workflow::SCHEDULE_TYPES[:daily],
      events: [{
                 wf_node: 1, data: { schedule_data: { 'timezone' => 'Chennai', 'type' => Workflow::SCHEDULE_TYPES[:daily], 'hour' => 0, 'minute' => 0 } },
                 workspace_id: workspace_id,
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'test',
                 nodes: [
                   { label: 'Condition task title', wf_node: 20001, data: { all: [{ 'evaluate_on': 'task', 'name': 'title', 'parent_value': '', 'multilevel_key': 'Task Fields', 'multilevel_label': 'Task Fields.Title', 'operator': 'is', 'value': title }, { 'evaluate_on': 'task', 'name': 'status', 'parent_value': '', 'multilevel_key': 'Task Fields', 'multilevel_label': 'Task Fields.Status', 'operator': 'is', 'value': '2' }] } },
                   action_set_priority_high('parent_ticket')
                 ]
               }]
    }
  end

  def get_webrequest_callback_params_hash(workflow_id, next_event_id, next_event_node_id, ticket_display_id, process_id)
    { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                      metadata: { entity_id: 'INC-2', timestamp: 1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                  preview_code: 'ticket_1_60007', workflow_id: workflow_id, event_context_request: true, next_event_id: next_event_id,
                                  node_id: next_event_node_id, source: ticket_display_id, source_type: 'Helpdesk::Ticket',
                                  request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
  end

  def initialize_executor(mod)
    case mod
    when Workflow::WF_MODULES_LIST['ticket']
      Workflow::Scheduled::TicketExecutor
    when Workflow::WF_MODULES_LIST['problem'], Workflow::WF_MODULES_LIST['change'], Workflow::WF_MODULES_LIST['release']
      Workflow::Scheduled::ItilExecutor
    when Workflow::WF_MODULES_LIST['configitem']
      Workflow::Scheduled::CmdbExecutor
    when Workflow::WF_MODULES_LIST['ittask']
      Workflow::Scheduled::TaskExecutor
    when Workflow::WF_MODULES_LIST['applicationuser']
      Workflow::Scheduled::SoftwareUserExecutor
    else
      raise ArgumentError, 'Unsupported module: #{mod}'
    end
  end

  def create_ticket_task(params)
    entity = create_ticket({})
    task = create_task(params.merge({ taskable_type: entity.class.name, taskable_id: entity.id, skip_validation: true }))
    task.created_at = params[:created_at] if params.key?(:created_at)
    task.save(validate: false)
    entity
  end

  def initialize_entity(module_id, params)
    case module_id
    when Workflow::WF_MODULES_LIST['ticket']
      create_ticket(params)
    when Workflow::WF_MODULES_LIST['problem']
      create_problem(params.except(:status))
    when Workflow::WF_MODULES_LIST['change']
      create_change(params.except(:status))
    when Workflow::WF_MODULES_LIST['release']
      create_release(params)
    when Workflow::WF_MODULES_LIST['configitem']
      create_config_item({ name: "test_asset_#{Time.now.to_i}", ci_type_id: params[:ci_type_id] })
    when Workflow::WF_MODULES_LIST['ittask']
      create_ticket_task(params)
    when Workflow::WF_MODULES_LIST['applicationuser']
      create_app_user(params)
    end
  end

  def set_fields(module_id, entity, params)
    return unless module_id != Workflow::WF_MODULES_LIST['applicationuser']
    entity.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
    entity.status = params[:status] if params.key?(:status)
    entity.created_at = params[:created_at] if params.key?(:created_at)
    if module_id == Workflow::WF_MODULES_LIST['configitem']
      entity.safe_send(:save)
    else
      entity.safe_send(:save, validate: false)
    end
  end

  def create_entity(module_id, params = {})
    entity = initialize_entity(module_id, params)
    set_fields(module_id, entity, params)
    entity
  end

  def get_source_type(module_id)
    case module_id
    when Workflow::WF_MODULES_LIST['ticket']
      'Helpdesk::Ticket'
    when Workflow::WF_MODULES_LIST['problem']
      'Itil::Problem'
    when Workflow::WF_MODULES_LIST['change']
      'Itil::Change'
    when Workflow::WF_MODULES_LIST['release']
      'Itil::Release'
    when Workflow::WF_MODULES_LIST['configitem']
      'Cmdb::ConfigItem'
    when Workflow::WF_MODULES_LIST['ittask']
      'Itil::ItTask'
    else
      'Helpdesk::Ticket'
    end
  end
end
