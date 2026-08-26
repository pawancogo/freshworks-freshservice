# frozen_string_literal: true

module WorkflowV2ExecutionHelper
  extend ActiveSupport::Concern
  include UsersHelper
  include WorkflowsHelper

  # Enhanced helper methods for er_subflows testing
  def create_complex_workflow(workflow_type)
    case workflow_type
    when :linear_action_chain
      create_linear_action_workflow
    when :conditional_branching
      create_conditional_workflow
    when :webrequest_callback
      create_webrequest_workflow
    when :timer_delay
      create_timer_workflow
    when :orchestration_integration
      create_orchestration_workflow
    when :multi_path_complex
      create_complex_multi_path_workflow
    else
      raise ArgumentError, "Unknown workflow type: #{workflow_type}"
    end
  end

  def simple_action_hash(wf_node, field_name, value, label = 'Update Field')
    action_hash(wf_node, 'ticket', label, field_name, value)
  end

  def condition_hash(wf_node, field_name, operator, value, label = 'Check Condition')
    filter_hash(wf_node, :any, 'ticket', field_name, operator, value, label)
  end

  def webrequest_hash(wf_node, url, label = 'Make HTTP Request')
    {
      wf_node: wf_node,
      data: {
        request_type: 1, # GET
        url: url,
        osr_config: {},
        authentication: { auth_type: 3 },
        headers: { 'Content-Type' => 'application/json' },
        title: label,
        label_id: '1'
      },
      label: label
    }
  end

  def timer_hash(wf_node, duration, label = 'Wait Timer')
    {
      wf_node: wf_node,
      data: {
        timer_type: 'business_hours',
        hours: duration,
        label_id: '1'
      },
      label: label
    }
  end

  def orchestration_hash(wf_node, app_name, action, label = 'Orchestration Action')
    {
      wf_node: wf_node,
      data: {
        name: 'trigger_app',
        value: action,
        orch_configs: 'config',
        params: { 'param1' => 'value1' },
        app_name: app_name,
        label_id: '1',
        osr_config: {}
      },
      label: label
    }
  end

  def expression_hash(wf_node, label_id, label, output_type, expression)
    { wf_node: wf_node, data: { output_type: output_type, exp_body: expression, label_id: label_id }, label: label}
  end

  def wf_execution_job_id(account_id, jid, workflow_id)
    Itil::RedisKeys::WORKFLOW_EXECUTION_ID % { account_id: account_id, jid: jid, workflow_id: workflow_id }
  end

  def sf_execution_job_id(account_id, jid, evaluate_on_id, sf_node_id)
    Itil::RedisKeys::SUBFLOW_EXECUTION_ID % { account_id: account_id, jid: jid, evaluate_on_id: evaluate_on_id, subflow_node_id: sf_node_id }
  end

  def wf_s3_file_path(execution_jid)
    Workflow::FunctionalDataUtil::CONTEXT_DATA_FILE_NAME % { job_id: execution_jid }
  end

  def sf_s3_file_path(evaluate_on_id, sf_node_id, execution_jid, iteration = 0)
    Workflow::FunctionalDataUtil::CONTEXT_DATA_SUBFLOW_FILE_NAME % {
      evaluate_on_id: evaluate_on_id,
      job_id: execution_jid,
      subflow_node_id: sf_node_id,
      iteration: iteration
    }
  end

  def create_test_workflow(workflow_config)
    workflow_hash = {
      name: "Test Workflow - #{Faker::Name.name}",
      description: 'Test workflow for er_subflows',
      status: Workflow::STATES[:active],
      position: 1,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      additional_config: workflow_config[:additional_config],
      workspace_id: Workspace.current.display_id,
      events: workflow_config[:events]
    }
    create_consolidated_workflow(workflow_hash)
  end

  # Factory methods for different workflow patterns
  def create_linear_action_workflow
    {
      additional_config: {
        1 => { c: '1', r: '1' },
        40001 => { c: '2', r: '1' },
        40002 => { c: '3', r: '1' },
        40003 => { c: '4', r: '1' }
      },
      events: [{
        wf_node: 1,
        data: { events: [{ name: 'ticket_action', value: 'create' }] },
        flow: { 1 => 40001, 40001 => 40002, 40002 => 40003 },
        label: 'Linear Action Chain',
        nodes: [
          action_hash(40001, 'ticket', 'Set Priority', 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]),
          action_hash(40002, 'ticket', 'Set Urgency', 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]),
          action_hash(40003, 'ticket', 'Set Impact', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
  end

  def create_conditional_workflow
    {
      additional_config: {
        1 => { c: '1', r: '1' },
        20001 => { c: '2', r: '1' },
        40001 => { c: '3', r: '1' },
        40002 => { c: '4', r: '1' }
      },
      events: [{
        wf_node: 1,
        data: { events: [{ name: 'priority', from: '--', to: '--' }] },
        flow: { 1 => 20001, 20001 => { 1 => 40001, 2 => 40002 } },
        label: 'Conditional Branching',
        nodes: [
          filter_hash(20001, :any, 'ticket', 'status', 'is', ::Ticket::TicketField::TicketStatus::OPEN, 'Check if Open'),
          action_hash(40001, 'ticket', 'High Priority Action', 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]),
          action_hash(40002, 'ticket', 'Low Priority Action', 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:low])
        ]
      }]
    }
  end

  def create_webrequest_workflow
    {
      additional_config: {
        1 => { c: '1', r: '1' },
        55003 => { c: '2', r: '1' },
        2 => { c: '3', r: '1' },
        40001 => { c: '4', r: '1' }
      },
      events: [
        {
          wf_node: 1,
          data: { events: [{ name: 'ticket_action', value: 'create' }] },
          flow: { 1 => 55003, 55003 => 2 },
          label: 'Trigger Event',
          nodes: [
            {
              wf_node: 55003,
              data: {
                request_type: 1,
                url: 'https://httpbin.org/json',
                osr_config: {},
                authentication: { auth_type: 3 },
                headers: { 'Content-Type' => 'application/json' },
                title: 'External API Call',
                label_id: '1'
              },
              label: 'Make HTTP Request'
            }
          ]
        },
        {
          wf_node: 2,
          data: { events: [] },
          flow: { 2 => 40001 },
          label: 'Callback Event',
          nodes: [
            action_hash(40001, 'ticket', 'Update after API', 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
          ]
        }
      ]
    }
  end

  def subflow_with_hidden_events(name = Faker::Name.name, status = Workflow::STATES[:active])
    subflow_hash = {
      name: name, description: '',
      status: status, position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: 3,
      additional_config: { 11001 => { c: '1', r: '1' }, 20_001 => { c: '2', r: '1' }, 40_001 => { c: '3', r: '1' } },
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [{
        wf_node: 11001,
        input_data: [],
        output_data: [],
        flow: { 11001 => 65001, 65001 => 55003, 55003 => 2 },
        nodes: [
          expression_hash(65001, 1, 'Expression Node', '3', '2==2'),
          webrequest_hash(55003, 'https://httpbin.org/get')
        ]
      }],
      events: [
        {
          wf_node: 2,
          data: { events: [] },
          flow: { 2 => 40001 },
          additional_config: { visible: 0, type: 3 },
          label: 'Callback Event',
          nodes: [simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])]
        }
      ]
    }
    create_consolidated_subflow(subflow_hash)
  end

  def create_subflow_approval_sets(approval_set_ids, statuses, hidden_event_id, wf_jid, subflow_node_id)
    approval_sets = []
    1.upto(approval_set_ids.length) do |i|
      approval_sets << {
        '_model' => 'approval_set',
        'config_type' => 1,
        'created_at' => '2025-03-17T10:43:04Z',
        'current_approval' => nil,
        'id' => approval_set_ids[i - 1],
        'name' => 'Subflow Approval Set',
        'status' => statuses[i - 1],
        'updated_at' => '2025-03-17T10:43:13Z',
        'user_id' => 2795,
        'wf_event_id' => hidden_event_id,
        'wf_jid' => wf_jid,
        'additional_data' => {
          'workflow' => {
            'subflow_node_id' => subflow_node_id
          }
        }
      }
    end
    approval_sets
  end

  def map_subflow_gating_key(hidden_event, wf_jid, subflow_node_id)
    redis_key = ::Itil::RedisKeys::SF_EXECUTION_LOCK % {
      account_id: Account.current.id,
      mod_type: @ticket.class.name.demodulize.downcase,
      mod_id: @ticket.display_id,
      wf_jid: wf_jid,
      event_id: hidden_event.id,
      subflow_node_id: subflow_node_id
    }
    BaseRedis.set_key(redis_key, 'LOCKED')
  end

  def get_subflow_gating_key(wf_jid, hidden_event_id, subflow_node_id)
    redis_key = ::Itil::RedisKeys::SF_EXECUTION_LOCK % {
      account_id: Account.current.id,
      mod_type: @ticket.class.name.demodulize.downcase,
      mod_id: @ticket.display_id,
      wf_jid: wf_jid,
      event_id: hidden_event_id,
      subflow_node_id: subflow_node_id
    }
    BaseRedis.get_key(redis_key)
  end

  def delete_subflow_gating_key(wf_jid, hidden_event_id, subflow_node_id)
    redis_key = ::Itil::RedisKeys::SF_EXECUTION_LOCK % {
      account_id: Account.current.id,
      mod_type: @ticket.class.name.demodulize.downcase,
      mod_id: @ticket.display_id,
      wf_jid: wf_jid,
      event_id: hidden_event_id,
      subflow_node_id: subflow_node_id
    }
    BaseRedis.remove_key(redis_key)
  end

  def workflow_with_hidden_event(name = Faker::Name.name, status = Workflow::STATES[:active])
    workflow_config = {
      name: name, description: '',
      status: status, position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: nil,
      workspace_id: Workspace.primary_workspace_display_id,
      additional_config: { 1 => { c: '1', r: '1' }, 65001 => { c: '2', r: '1' }, 55003 => { c: '3', r: '1' }, 2 => { c: '4', r: '1' } },
      events: [
        {
          wf_node: 1,
          data: { events: [{ name: 'ticket_action', value: 'create' }] },
          flow: { 1 => 65001, 65001 => 55003, 55003 => 2 },
          label: 'Trigger Event',
          nodes: [
            expression_hash(65001, 1, 'Expression Node', '3', '2==2'),
            webrequest_hash(55003, 'https://httpbin.org/get')
          ]
        },
        {
          wf_node: 2,
          data: { events: [] },
          flow: { 2 => 40001 },
          additional_config: { visible: 0, type: 3 },
          label: 'Callback Event',
          nodes: [simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])]
        }
      ]
    }

    create_consolidated_workflow(workflow_config)
  end

  def create_timer_workflow
    {
      additional_config: {
        1 => { c: '1', r: '1' },
        65001 => { c: '2', r: '1' },
        40001 => { c: '3', r: '1' }
      },
      events: [{
        wf_node: 1,
        data: { events: [{ name: 'ticket_action', value: 'create' }] },
        flow: { 1 => 65001, 65001 => 40001 },
        label: 'Timer Workflow',
        nodes: [
          {
            wf_node: 65001,
            data: {
              timer_type: 'business_hours',
              hours: 2,
              label_id: '1'
            },
            label: 'Wait 2 Hours'
          },
          action_hash(40001, 'ticket', 'After Timer Action', 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
        ]
      }]
    }
  end

  def create_orchestration_workflow
    {
      additional_config: {
        1 => { c: '1', r: '1' },
        70001 => { c: '2', r: '1' },
        2 => { c: '3', r: '1' },
        40001 => { c: '4', r: '1' }
      },
      events: [
        {
          wf_node: 1,
          data: { events: [{ name: 'ticket_action', value: 'create' }] },
          flow: { 1 => 70001, 70001 => 2 },
          label: 'Orchestration Trigger',
          nodes: [
            {
              wf_node: 70001,
              data: {
                name: 'trigger_app',
                value: 'getUserDetails',
                orch_configs: 'config_data',
                params: { 'user_id' => '{{ticket.requester_id}}', 'action' => 'get_details' },
                app_name: 'user_management_app',
                label_id: '1',
                osr_config: {}
              },
              label: 'Get User Details'
            }
          ]
        },
        {
          wf_node: 2,
          data: { events: [] },
          flow: { 2 => 40001 },
          label: 'Orchestration Callback',
          nodes: [
            action_hash(40001, 'ticket', 'Update with User Info', 'description', 'Updated with user details from orchestration')
          ]
        }
      ]
    }
  end

  def create_complex_multi_path_workflow
    {
      additional_config: {
        1 => { c: '1', r: '1' },
        20001 => { c: '2', r: '1' },
        20002 => { c: '3', r: '1' },
        40001 => { c: '4', r: '1' },
        40002 => { c: '5', r: '1' },
        40003 => { c: '6', r: '1' },
        55003 => { c: '7', r: '1' },
        2 => { c: '8', r: '1' }
      },
      events: [
        {
          wf_node: 1,
          data: { events: [{ name: 'ticket_action', value: 'create' }] },
          flow: {
            1 => 20001,
            20001 => { 1 => 40001, 2 => 20002 },
            20002 => { 1 => 55003, 2 => 40002 },
            40001 => 40003,
            55003 => 2
          },
          label: 'Complex Multi-Path Workflow',
          nodes: [
            filter_hash(20001, :any, 'ticket', 'priority', 'is', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], 'Check High Priority'),
            filter_hash(20002, :any, 'ticket', 'urgency', 'is', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high], 'Check High Urgency'),
            action_hash(40001, 'ticket', 'High Priority Path', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]),
            action_hash(40002, 'ticket', 'Normal Path', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium]),
            action_hash(40003, 'ticket', 'Final Action', 'status', ::Ticket::TicketField::TicketStatus::RESOLVED),
            {
              wf_node: 55003,
              data: {
                request_type: 1,
                url: 'https://httpbin.org/delay/1',
                osr_config: {},
                authentication: { auth_type: 3 },
                headers: {},
                title: 'API Call in Branch',
                label_id: '1'
              },
              label: 'External API in Branch'
            }
          ]
        },
        {
          wf_node: 2,
          data: { events: [] },
          flow: { 2 => 40003 },
          label: 'API Callback Event',
          nodes: []
        }
      ]
    }
  end

  # Test data factories
  def create_test_ticket_with_associations
    group = create_group(@account)
    agent = add_agent(@account, name: Faker::Name.name, email: Faker::Internet.email, active: 1, role: 1, agent: 1, role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s], ticket_permission: 1)

    create_ticket({
      status: ::Ticket::TicketField::TicketStatus::OPEN,
      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
      urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
      impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:low],
      responder_id: agent.id,
      group_id: group.id
    }, group)
  end

  def create_workflow_with_custom_fields
    # Create custom fields for testing
    create_custom_field(:string, {
      column_name: 'cf_text01',
      label: 'Custom Text',
      name: 'cf_custom_text'
    })

    create_custom_field(:bigint, {
      column_name: 'cf_bigint01',
      label: 'Custom Number',
      name: 'cf_custom_number'
    })

    # Return workflow config that uses custom fields
    {
      additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1,
        data: { events: [{ name: 'ticket_action', value: 'create' }] },
        flow: { 1 => 40001 },
        label: 'Custom Fields Test',
        nodes: [
          {
            wf_node: 40001,
            data: {
              target: 'ticket',
              actions: [
                { name: 'cf_custom_text', value: 'Test Custom Value' },
                { name: 'cf_custom_number', value: 12345 }
              ]
            },
            label: 'Set Custom Fields'
          }
        ]
      }]
    }
  end

  # Helper method to create loop-based approval sets with iteration data
  def create_loop_approval_sets(approval_set_ids, statuses, hidden_event_id, wf_jid, loop_node_id, current_iterations, subflow_node_id = nil)
    approval_sets = []
    1.upto(approval_set_ids.length) do |i|
      additional_data = {
        'workflow' => {
          'loop_node_id' => loop_node_id,
          'current_iteration' => current_iterations[i - 1]
        }
      }
      additional_data['workflow']['subflow_node_id'] = subflow_node_id if subflow_node_id.present? && subflow_node_id != 0

      approval_sets << {
        '_model' => 'approval_set',
        'config_type' => 1,
        'created_at' => '2025-03-17T10:43:04Z',
        'current_approval' => nil,
        'id' => approval_set_ids[i - 1],
        'name' => 'Loop Approval Set',
        'status' => statuses[i - 1],
        'updated_at' => '2025-03-17T10:43:13Z',
        'user_id' => 2795,
        'wf_event_id' => hidden_event_id,
        'wf_jid' => wf_jid,
        'additional_data' => additional_data
      }
    end
    approval_sets
  end
end
