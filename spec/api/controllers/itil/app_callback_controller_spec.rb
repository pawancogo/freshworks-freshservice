# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::AppCallbacksController, type: :controller, v2_controller: true do
  before { setup }
  include WorkflowsHelper
  include TestCaseMethods
  include TicketHelper
  include ApiV2Helper

  before(:each) do
    stub_private_api
    login_admin
    Account.current.workflows.destroy_all
  end

  it 'should handle_webrequest ' do
    workflow = create_workflow({ account_id: @account.id, module_id: 4,
                                 additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
    workflow2 = create_workflow({ account_id: @account.id, module_id: 4,
                                additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } }, 40001 => { c: '3', r: '1' } })
    workflow.reload
    workflow2.reload
    event = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                         flow: { 1 => 55001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow.id)
    event2 = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: { 1 => 55001 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow2.id)
    params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: {key: 'value'}, response_body: {text1: 'ABC'},
                                    metadata: { workflow_id:1, entity_id:'INC-2', timestamp:1595013053393, start_time:'17 Jul 2020 19:10:51', success:'true', end_time:'17 Jul 2020 19:10:53', preview_code:'ticket_1_60007'}
                                    } } }
    payload = {iss: 'wf_webrequest', exp: (Time.zone.now + 100.minutes).to_i, source: 2, source_type: 'Helpdesk::Ticket', node_id: 1}
    wf_event_hash = { workflow.id.to_s => event.id, workflow2.id.to_s => event2.id }
    webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
    allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
    request.env['HTTP_EVENT_HASH'] = wf_event_hash.to_json
    post :handle_webrequest, params: construct_params(params_hash)[:params]
    assert_response 202
  end

  context 'seamless execution' do
    it 'should handle_webrequest - seamless exe flag enabled' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      workflow_hash = {
        name: 'Set impact as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow_hash2 = {
        name: 'Set urgency as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      process_id = SecureRandom.uuid
      workflow1 = create_consolidated_workflow(workflow_hash)
      workflow2 = create_consolidated_workflow(workflow_hash2)
      workflow1.reload
      workflow2.reload
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: {key: 'value'}, response_body: {text1: 'ABC'},
                                      metadata: { entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53', preview_code: 'ticket_1_60007', workflow_id: workflow2.id, event_context_request: true, next_event_id: workflow2.events.first.id, node_id: workflow2.events.first.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket', request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true}
                                      } } }

      payload = {iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1}
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
      current_wf_data = { 'user' => User.current.id, 'current_transaction' => 'update', 'matched_workflows' => [workflow1.id, workflow2.id],
                          'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' } }
      test_obj = Object.new.extend(Va::EventContext)
      test_obj.instance_variable_set('@current_wf_data', current_wf_data)
      test_obj.instance_variable_set('@evaluate_on', ticket)
      allow(Current).to receive(:wf_jid).and_return(process_id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:web_orch_event).and_return(workflow2.events.first)
      test_obj.store_event_context
      request.env['HTTP_AUTOMATOR_EVENT'] = [workflow2.id].to_json
      allow_any_instance_of(User).to receive(:system_user?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
      Sidekiq::Testing.inline! do
        post :handle_webrequest, params: construct_params(params_hash)[:params]
      end
      ticket.reload
      expect(ticket.impact).to eq(3)
      expect(ticket.urgency).to eq(3)
    ensure
      workflow1.destroy
      workflow2.destroy
      ticket.destroy
    end

    it 'should resume webrequest execution and should not trigger other workflows if no workflows are available when er_wf_execution_job_id flag is enabled' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 55001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1, data:  { performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s }, events: [{ name: 'ticket_action', value: 'create' }] },
                   flow: { 1 => 55001, 55001 => 2 } , label: 'Ticket Updated',
                   nodes: [
                     {
                       label: 'Fetch users', wf_node: 55001,
                       data: { request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' }
                     }
                   ]
                 }, {
                   wf_node: 2, label: 'Web Request Response', data: { performer: { type:'3' }, events: [] }, flow: { 2 => 40001 }, additional_config: { visible: 0, type: 3 },
                   nodes:[
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }]
      }
      process_id = SecureRandom.uuid
      workflow = create_consolidated_workflow(workflow_hash)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                      metadata: { entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                  preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                  node_id: workflow.events.second.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket',
                                                  request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
      payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

      current_wf_data = { 'user' => User.current.id, 'matched_workflows' => [] }
      test_obj = Object.new.extend(Va::EventContext)
      test_obj.instance_variable_set('@current_wf_data', current_wf_data)
      test_obj.instance_variable_set('@evaluate_on', ticket)
      allow(Current).to receive(:wf_jid).and_return(process_id)
      allow(Current).to receive(:wf_locked).and_return(workflow.events.second)
      test_obj.store_event_context

      allow_any_instance_of(User).to receive(:system_user?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:blocked?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(SecureRandom.uuid)
      Sidekiq::Testing.inline! do
        post :handle_webrequest, params: construct_params(params_hash)[:params]
      end
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      workflow.destroy
      ticket.destroy
    end

    it 'should resume webrequest execution and should not trigger other workflows if no workflows are available when er_wf_execution_job_id flag is disabled' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 55001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1, data:  { performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s }, events: [{ name: 'ticket_action', value: 'create' }] },
                   flow: { 1 => 55001, 55001 => 2 } , label: 'Ticket Updated',
                   nodes: [
                     {
                       label: 'Fetch users', wf_node: 55001,
                       data: { request_type: 1, url: Faker::Internet.url, title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' }
                     }
                   ]
                 }, {
                   wf_node: 2, label: 'Web Request Response', data: { performer: { type:'3' }, events: [] }, flow: { 2 => 40001 }, additional_config: { visible: 0, type: 3 },
                   nodes:[
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }]
      }
      process_id = SecureRandom.uuid
      workflow = create_consolidated_workflow(workflow_hash)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                      metadata: { entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                  preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                  node_id: workflow.events.second.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket',
                                                  request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
      payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

      current_wf_data = { 'user' => User.current.id, 'matched_workflows' => [] }
      test_obj = Object.new.extend(Va::EventContext)
      test_obj.instance_variable_set('@current_wf_data', current_wf_data)
      test_obj.instance_variable_set('@evaluate_on', ticket)
      allow(Current).to receive(:wf_jid).and_return(process_id)
      allow(Current).to receive(:wf_locked).and_return(workflow.events.second)
      test_obj.store_event_context

      allow_any_instance_of(User).to receive(:system_user?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:blocked?).and_return(true)
      Sidekiq::Testing.inline! do
        post :handle_webrequest, params: construct_params(params_hash)[:params]
      end
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      workflow.destroy
      ticket.destroy
    end

    it 'should raise exception when workflow run ID is nil for load_context_data' do
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 55001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1, data:  { performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s }, events: [{ name: 'ticket_action', value: 'create' }] },
                   flow: { 1 => 55001, 55001 => 2 } , label: 'Ticket Updated',
                   nodes: [
                     {
                       label: 'Fetch users', wf_node: 55001,
                       data: { request_type: 1, url: Faker::Internet.url, title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' }
                     }
                   ]
                 }, {
                   wf_node: 2, label: 'Web Request Response', data: { performer: { type:'3' }, events: [] }, flow: { 2 => 40001 }, additional_config: { visible: 0, type: 3 },
                   nodes:[
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }]
      }
      process_id = SecureRandom.uuid
      workflow = create_consolidated_workflow(workflow_hash)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                      metadata: { entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                  preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                  node_id: workflow.events.second.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket',
                                                  request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
      payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

      current_wf_data = { 'user' => User.current.id, 'matched_workflows' => [] }
      test_obj = Object.new.extend(Va::EventContext)
      test_obj.instance_variable_set('@current_wf_data', current_wf_data)
      test_obj.instance_variable_set('@evaluate_on', ticket)
      allow(Current).to receive(:wf_jid).and_return(process_id)
      allow(Current).to receive(:wf_locked).and_return(workflow.events.second)
      test_obj.store_event_context

      allow_any_instance_of(User).to receive(:system_user?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:blocked?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(nil)
      # When load_job_id is nil, load_context_data should raise so the workflow does not update the ticket
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data)
        .and_raise(Workflow::Exceptions::Common::JidException.new('execution_job_id is nil'))
      Sidekiq::Testing.inline! do
        post :handle_webrequest, params: construct_params(params_hash)[:params]
      end
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      workflow.destroy
      ticket.destroy
    end

    it 'log exception if saving ticket raises error' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 55001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1, data:  { performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s }, events: [{ name: 'ticket_action', value: 'create' }] },
                   flow: { 1 => 55001, 55001 => 2 } , label: 'Ticket Updated',
                   nodes: [
                     {
                       label: 'Fetch users', wf_node: 55001,
                       data: { request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' }
                     }
                   ]
                 }, {
                   wf_node: 2, label: 'Web Request Response', data: { performer: { type:'3' }, events: [] }, flow: { 2 => 40001 }, additional_config: { visible: 0, type: 3 },
                   nodes:[
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }]
      }
      process_id = SecureRandom.uuid
      workflow = create_consolidated_workflow(workflow_hash)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                      metadata: { entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                  preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                  node_id: workflow.events.second.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket',
                                                  request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
      payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

      current_wf_data = { 'user' => User.current.id, 'matched_workflows' => [] }
      test_obj = Object.new.extend(Va::EventContext)
      test_obj.instance_variable_set('@current_wf_data', current_wf_data)
      test_obj.instance_variable_set('@evaluate_on', ticket)
      allow(Current).to receive(:wf_jid).and_return(process_id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workflow_event).and_return(workflow.events.second)
      test_obj.store_event_context

      allow_any_instance_of(User).to receive(:system_user?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:blocked?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_raise(StandardError)

      # assigning the ticket impact before execution to a variable
      ticket_impact = ticket.impact
      Sidekiq::Testing.inline! do
        post :handle_webrequest, params: construct_params(params_hash)[:params]
      end
      ticket.reload
      expect(ticket.impact).to eq(ticket_impact)
    ensure
      workflow.destroy
      ticket.destroy
    end

    it 'should not save ticket if validation errors are present' do
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 55001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1, data:  { performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s }, events: [{ name: 'ticket_action', value: 'create' }] },
                   flow: { 1 => 55001, 55001 => 2 } , label: 'Ticket Updated',
                   nodes: [
                     {
                       label: 'Fetch users', wf_node: 55001,
                       data: { request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1' }
                     }
                   ]
                 }, {
                   wf_node: 2, label: 'Web Request Response', data: { performer: { type:'3' }, events: [] }, flow: { 2 => 40001 }, additional_config: { visible: 0, type: 3 },
                   nodes:[
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }]
      }
      process_id = SecureRandom.uuid
      workflow = create_consolidated_workflow(workflow_hash)
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                      metadata: { entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                  preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                  node_id: workflow.events.second.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket',
                                                  request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
      payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1 }
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

      current_wf_data = { 'user' => User.current.id, 'matched_workflows' => [] }
      test_obj = Object.new.extend(Va::EventContext)
      test_obj.instance_variable_set('@current_wf_data', current_wf_data)
      test_obj.instance_variable_set('@evaluate_on', ticket)
      allow(Current).to receive(:wf_jid).and_return(process_id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workflow_event).and_return(workflow.events.second)
      test_obj.store_event_context

      allow_any_instance_of(User).to receive(:system_user?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
      allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:blocked?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:errors).and_return({ planned_end_date: ['should be greater than Start Date'] })

      # assigning the ticket impact before execution to a variable
      ticket_impact = ticket.impact
      Sidekiq::Testing.inline! do
        post :handle_webrequest, params: construct_params(params_hash)[:params]
      end
      ticket.reload
      expect(ticket.impact).to eq(ticket_impact)
    ensure
      workflow.destroy
      ticket.destroy
    end

    it 'should handle_webrequest - seamless exe flag disabled' do
      workflow_hash = {
        name: 'Set impact as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow_hash2 = {
        name: 'Set urgency as high when ticket is created', description: 'attachments testing',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow1 = create_consolidated_workflow(workflow_hash)
      workflow2 = create_consolidated_workflow(workflow_hash2)
      workflow1.reload
      workflow2.reload
      process_id = SecureRandom.uuid
      ticket = create_ticket({ subject: Faker::Lorem.sentence,
                               description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
      params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: {key: 'value'}, response_body: {text1: 'ABC'},
                                      metadata: { entity_id: 'INC-2', timestamp:1595013053393, wf_jid: process_id, event_context_request: true, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53', preview_code: 'ticket_1_60007', workflow_id: workflow2.id, next_event_id: workflow2.events.first.id, node_id: workflow2.events.first.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket', request_id: UUIDTools::UUID.timestamp_create.hexdigest, new_request: true}
                                      } } }

      payload = {iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1}
      webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
      allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
      current_wf_data = { 'user' => User.current.id, 'current_transaction' => 'update', 'matched_workflows' => [workflow1.id, workflow2.id],
                          'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' } }
      test_obj = Object.new.extend(Va::EventContext)
      test_obj.instance_variable_set('@current_wf_data', current_wf_data)
      test_obj.instance_variable_set('@evaluate_on', ticket)
      allow(Current).to receive(:wf_jid).and_return(process_id)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:workflow_event).and_return(workflow2.events.first)
      test_obj.store_event_context
      request.env['HTTP_AUTOMATOR_EVENT'] = [workflow2.id].to_json
      allow_any_instance_of(User).to receive(:system_user?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(false)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
      allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      Sidekiq::Testing.inline! do
        post :handle_webrequest, params: construct_params(params_hash)[:params]
      end
      ticket.reload
      expect(ticket.impact).to eq(1)
      expect(ticket.urgency).to eq(3)
    ensure
      workflow1.destroy
      workflow2.destroy
      ticket.destroy
    end
  end

  it 'should render 422 if the redis key is not set' do
    workflow_hash = {
      name: 'Set impact as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
        flow: { 1 => 40001 }, label: 'State changed',
        nodes: [
          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
    workflow_hash2 = {
      name: 'Set urgency as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
        flow: { 1 => 40001 }, label: 'State changed',
        nodes: [
          action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
    workflow1 = create_consolidated_workflow(workflow_hash)
    workflow2 = create_consolidated_workflow(workflow_hash2)
    workflow1.reload
    workflow2.reload
    process_id = SecureRandom.uuid
    ticket = create_ticket({ subject: Faker::Lorem.sentence,
                             description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
    params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: {key: 'value'}, response_body: {text1: 'ABC'},
                                    metadata: { workflow_id:1, entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53', preview_code: 'ticket_1_60007', wf_jid: process_id, event_context_request: true, workflow_id: workflow2.id, next_event_id: workflow2.events.first.id, node_id: workflow2.events.first.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket', request_id: UUIDTools::UUID.timestamp_create.hexdigest, new_request: true}
                                    } } }

    payload = {iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1}
    webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
    allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
    current_wf_data = { 'user' => User.current.id, 'current_transaction' => 'update', 'matched_workflows' => [workflow1.id, workflow2.id],
                        'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' } }
    test_obj = Object.new.extend(Va::EventContext)
    test_obj.instance_variable_set('@current_wf_data', current_wf_data)
    test_obj.instance_variable_set('@evaluate_on', ticket)
    allow(Current).to receive(:wf_jid).and_return(process_id)
    allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
    test_obj.store_event_context
    request.env['HTTP_AUTOMATOR_EVENT'] = [workflow2.id].to_json
    allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
    allow_any_instance_of(Account).to receive(:wf_context_read_log?).and_return(false)
    Sidekiq::Testing.inline! do
      post :handle_webrequest, params: construct_params(params_hash)[:params]
    end
    expect(response.status).to eq(422)
  ensure
    workflow1.destroy
    workflow2.destroy
    ticket.destroy
  end

  it 'should render 422 if the redis key is not set' do
    workflow_hash = {
      name: 'Set impact as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
        flow: { 1 => 40001 }, label: 'State changed',
        nodes: [
          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
    workflow_hash2 = {
      name: 'Set urgency as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { performer: { type: (RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]).to_s }, events: ["name": 'ticket_action', "value": 'create'] },
        flow: { 1 => 40001 }, label: 'State changed',
        nodes: [
          action_hash(40001, 'ticket', 'set urgency as high', 'urgency', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
    workflow1 = create_consolidated_workflow(workflow_hash)
    workflow2 = create_consolidated_workflow(workflow_hash2)
    workflow1.reload
    workflow2.reload
    process_id = SecureRandom.uuid
    ticket = create_ticket({ subject: Faker::Lorem.sentence,
                             description: "<div style=\"font-family: &quot;Helvetica Neue&quot;, Helvetica, Arial, sans-serif; font-size: 13px;\"><p>We have an issue with our email server</p>\r\n</div>" })
    params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: {key: 'value'}, response_body: {text1: 'ABC'},
                                    metadata: { workflow_id:1, entity_id: 'INC-2', timestamp:1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53', preview_code: 'ticket_1_60007', wf_jid: process_id, event_context_request: true, workflow_id: workflow2.id, next_event_id: workflow2.events.first.id, node_id: workflow2.events.first.nodes.first.id, source: ticket.display_id, source_type: 'Helpdesk::Ticket', request_id: UUIDTools::UUID.timestamp_create.hexdigest, new_request: true}
                                    } } }

    payload = {iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: ticket.display_id, source_type: 'Helpdesk::Ticket', node_id: 1}
    webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
    allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)
    current_wf_data = { 'user' => User.current.id, 'current_transaction' => 'update', 'matched_workflows' => [workflow1.id, workflow2.id],
                        'current_events' => { 'priority' => [4, 3], 'due_by' => [nil, (Time.zone.now.to_time + 5.minutes).to_s], 'ticket_action' => 'update', 'incident' => 'update' } }
    test_obj = Object.new.extend(Va::EventContext)
    test_obj.instance_variable_set('@current_wf_data', current_wf_data)
    test_obj.instance_variable_set('@evaluate_on', ticket)
    allow(Current).to receive(:wf_jid).and_return(process_id)
    allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
    test_obj.store_event_context
    request.env['HTTP_AUTOMATOR_EVENT'] = [workflow2.id].to_json
    allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(false)
    allow_any_instance_of(Account).to receive(:wf_context_read_log?).and_return(true)

    # redis key not set, should render 422
    Sidekiq::Testing.inline! do
      params_hash[:data][:data][:metadata][:wf_context_write] = true
      post :handle_webrequest, params: construct_params(params_hash)[:params]
    end
    expect(response.status).to eq(422)

    # redis key is set, should enqueue the worker and delete the redis key
    redis_key = Itil::RedisKeys::WF_CONTEXT_VALIDATION % { wf_jid: process_id, workflow_id: workflow2.id }
    BaseRedis.set_key_and_expiry(redis_key, true, 20.minutes.to_i)
    Sidekiq::Testing.inline! do
      params_hash[:data][:data][:metadata][:wf_context_write] = true
      post :handle_webrequest, params: construct_params(params_hash)[:params]
    end
    ticket.reload
    expect(ticket.impact).to eq(1)
    expect(BaseRedis.get_key(redis_key)).to eq(nil)
  ensure
    workflow1.destroy
    workflow2.destroy
    ticket.destroy
  end
end
