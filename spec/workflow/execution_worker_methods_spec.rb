# frozen_string_literal: true
require 'rails_helper'

describe Workflow::ExecutionWorkerMethods do
  include TicketHelper
  include Workflow::FunctionalDataUtil
  include Va::Util
  include Workflow::QueueWorkflow
  include WorkflowsHelper

  context 'evaluate_on scenarios: nil and populated values' do
    let(:workflow) do
      double('Workflow',
             id: 1,
             workspace_id: 100,
             module_type: 'WebrequestModule',
             name: 'Workflow',
             nodes: double(find_by: node_obj),
             events: double(find_by: event))
    end
    let(:node_obj) { double('Node', id: 2, data: { label_id: 'label_123' }, wf_node: 'wf_node_123', label: 'Workflow Label') }
    let(:event) { double('Event', id: 4, store_node_context: nil, triggered_event: nil) }
    let(:account) { instance_double('Account', id: 1, workflows: double(find_by: workflow), wf_seamless_exe?: false, er_subflows?: false) }
    let(:meta_data) { { 'workflow_id' => 1, 'node_id' => 2, 'source_type' => 'Lego::LegoRecord', 'source' => 3, 'next_event_id' => 4 ,  'node_data' => { key: 'value' }.to_json } }
    let(:data_param) { { 'metadata' => meta_data, 'output' => {} } }
    let(:response) { { 'status' => 'success', 'system_message' => 'Workflow executed' } }
    let(:event_response) { double }
    let(:node_type) { double }
    let(:wf_trigger_event) { double }
    let(:object) { Workflow::ExecutionWorkerMethods }
    let(:node_type) { double('NodeType', to_s: 'event') }
    let(:job_id) { SecureRandom.hex(8) }

    before(:each) do
      @test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      allow(Account).to receive(:current).and_return(account)
      allow(NewRelic::Agent).to receive(:notice_error)
    end

    it 'logs an error when evaluate_on is nil' do
      stub_const('Lego::LegoRecord', Class.new)
      allow(Lego::LegoRecord).to receive(:find_by).and_return(nil)

      expect(Rails.logger).to receive(:info).with("wf_trigger_event #{wf_trigger_event}")
      expect(Rails.logger).to receive(:info).with("WORKFLOW::EXECUTIONWORKER:: hidden event before event processing -  and account_id: #{account.id}")

      @test_object.execute_special_event(data_param, response, event_response, node_type, wf_trigger_event)
    end

    it 'logs an error when wf_event_id in evaluate_on is nil when er_wf_execution_job_id flag is enabled' do
      stub_const('Lego::LegoRecord', Class.new)
      evaluate_on_mock = double('EvaluateOn',
                                wf_event_id: nil,
                                id: 123,
                                display_id: 'mock_display_id',
                                account_id: account.id,
                                human_display_id: 'human_display_mock')

      allow(Lego::LegoRecord).to receive(:find_by).and_return(evaluate_on_mock)
      Current.wf_jid = SecureRandom.hex(8)
      allow(account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_raise(StandardError, 'Mocked exception in load_job_id')
      expect(Rails.logger).to receive(:info).with("wf_trigger_event #{wf_trigger_event}")
      expect(Rails.logger).to receive(:info).with("WORKFLOW::EXECUTIONWORKER:: hidden event before event processing -  and account_id: #{account.id}")
      @test_object.execute_special_event(data_param, response, event_response, node_type, wf_trigger_event)
    end

    it 'logs an error when wf_event_id in evaluate_on is nil when er_wf_execution_job_id flag is disabled' do
      stub_const('Lego::LegoRecord', Class.new)
      evaluate_on_mock = double('EvaluateOn',
                                wf_event_id: nil,
                                id: 123,
                                display_id: 'mock_display_id',
                                account_id: account.id,
                                human_display_id: 'human_display_mock')

      allow(Lego::LegoRecord).to receive(:find_by).and_return(evaluate_on_mock)
      allow(account).to receive(:er_wf_execution_job_id?).and_return(false)
      allow(@test_object).to receive(:load_job_id).and_raise(StandardError, 'Mocked exception in load_job_id')
      expect(Rails.logger).to receive(:info).with("wf_trigger_event #{wf_trigger_event}")
      expect(Rails.logger).to receive(:info).with("WORKFLOW::EXECUTIONWORKER:: hidden event before event processing -  and account_id: #{account.id}")
      @test_object.execute_special_event(data_param, response, event_response, node_type, wf_trigger_event)
    end

    it 'captures the exception in rescue block while any issues occur in execute_special_event method' do
      stub_const('Lego::LegoRecord', Class.new)
      evaluate_on_mock = double('EvaluateOn',
                                wf_event_id: 4,
                                id: 123,
                                display_id: 'mock_display_id',
                                account_id: account.id,
                                human_display_id: 'human_display_mock')

      allow(Lego::LegoRecord).to receive(:find_by).and_return(evaluate_on_mock)
      expect(Rails.logger).to receive(:info).with("wf_trigger_event #{wf_trigger_event}")
      expect(Rails.logger).to receive(:info).with("WORKFLOW::EXECUTIONWORKER:: hidden event before event processing - #{evaluate_on_mock.wf_event_id} and account_id: #{account.id}")

      expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError), hash_including(:description))
      allow(evaluate_on_mock).to receive(:wf_event_id=).and_raise(StandardError, 'exception thrown in rescue block while executing')
      @test_object.execute_special_event(data_param, response, event_response, node_type, wf_trigger_event)
    end
  end

  it 'should check if hidden event has execution job ID set when er_wf_execution_job_id flag is enabled' do
      @test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      job_id = SecureRandom.hex(8)
      response = { 'status' => 'success', 'system_message' => 'Workflow executed' }
      event_response = {web_request_response: :execute}
      wf_trigger_events = []
      @account = @account.make_current
      ActsAsTenant.current_tenant = @account
      ticket = create_ticket
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}, }, 40001 => {c: '3', r: '1'}})
      workflow.reload
      event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                            flow: {1 => 55003, 55003 => 2} , data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      password = encrypt(Faker::Internet.password)
      args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: 'https://freshservice.com', osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
      web_node = create_node(args, event.id)
      hidden_event = create_event({wf_node: 2, label: 'Web Request Response',
                            flow: {2 => 40001}, data: {events: [], performer: {type: 3}}}, workflow.id)
      create_node({label: 'Test Node create parent', wf_node: 40001, flow: {}, data: {}, additional_config: {}}, hidden_event.id)

      allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)

      meta_datas = { 'workflow_id' => workflow.id, 'node_id' => web_node.id, 'source_type' => ticket.class.name, 'source' => ticket.display_id, 'next_event_id' => hidden_event.id ,  'node_data' => { key: 'value' }.to_json }
      data_params = { 'metadata' => meta_datas, 'output' => {} }

      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(job_id)
      result = @test_object.execute_special_event(data_params, response, event_response, :webrequest, wf_trigger_events)
      expect(result).to be_nil
    end

  it 'should check if hidden event has execution job ID set when er_wf_execution_job_id flag is disabled' do
    @test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    job_id = SecureRandom.hex(8)
    response = { 'status' => 'success', 'system_message' => 'Workflow executed' }
    event_response = {web_request_response: :execute}
    wf_trigger_events = []
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    ticket = create_ticket
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}, }, 40001 => {c: '3', r: '1'}})
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003, 55003 => 2} , data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: Faker::Internet.url, osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    hidden_event = create_event({wf_node: 2, label: 'Web Request Response',
                          flow: {2 => 40001}, data: {events: [], performer: {type: 3}}}, workflow.id)
    create_node({label: 'Test Node create parent', wf_node: 40001, flow: {}, data: {}, additional_config: {}}, hidden_event.id)

    allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)

    meta_datas = { 'workflow_id' => workflow.id, 'node_id' => web_node.id, 'source_type' => ticket.class.name, 'source' => ticket.display_id, 'next_event_id' => hidden_event.id ,  'node_data' => { key: 'value' }.to_json }
    data_params = { 'metadata' => meta_datas, 'output' => {} }

    allow(@test_object).to receive(:load_job_id).and_return(job_id)
    result = @test_object.execute_special_event(data_params, response, event_response, :webrequest, wf_trigger_events)
    expect(result).to be_nil
  end

  it 'should return if hidden event is not present and er_wf_execution_job_id is enabled' do
    @test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    job_id = SecureRandom.hex(8)
    response = { 'status' => 'success', 'system_message' => 'Workflow executed' }
    event_response = {web_request_response: :execute}
    wf_trigger_events = []
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
    ticket = create_ticket
    workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 55003 => {c: '2', r: '1'}}})
    workflow.reload
    event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                          flow: {1 => 55003, 55003 => 2} , data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
    password = encrypt(Faker::Internet.password)
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: Faker::Internet.url, osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password },  headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)

    meta_datas = { 'workflow_id' => workflow.id, 'node_id' => web_node.id, 'source_type' => ticket.class.name, 'source' => ticket.display_id, 'next_event_id' => nil ,  'node_data' => { key: 'value' }.to_json }
    data_params = { 'metadata' => meta_datas, 'output' => {} }

    allow(@test_object).to receive(:load_job_id).and_return(job_id)
    result = @test_object.execute_special_event(data_params, response, event_response, :webrequest, wf_trigger_events)
    expect(result).to be_nil
  end

  it 'should set current_iteration and total_iteration instance variables on evaluate_on for loop block' do
    @test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
    job_id = SecureRandom.hex(8)
    response = { 'status' => 'success', 'system_message' => 'Workflow executed' }
    event_response = { web_request_response: :execute }
    wf_trigger_events = []
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
    ticket = create_ticket
    workflow = create_workflow({ account_id: @account.id, module_id: 1, additional_config: { 1 => { c: '1', r: '1' }, 55003 => { c: '2', r: '1' } } })
    workflow.reload
    event = create_event({ wf_node: 1, label: 'Priority is changed from any to any ',
                           flow: { 1 => 55003, 55003 => 2 }, data: { events: [{ name: 'priority', from: '--', to: '--' }] } }, workflow.id)
    password = encrypt(Faker::Internet.password)
    args = { label: 'dasf', wf_node: 55003, data: { request_type: 1, url: Faker::Internet.url, osr_config: {}, authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: password }, headers: { 'Content-Type' => 'application/json' }, title: 'web1' }, additional_config: '--' }
    web_node = create_node(args, event.id)
    hidden_event = create_event({ wf_node: 2, label: 'Web Request Response',
                                  flow: { 2 => 40001 }, data: { events: [], performer: { type: 3 } } }, workflow.id)
    create_node({ label: 'Test Node create parent', wf_node: 40001, flow: {}, data: {}, additional_config: {} }, hidden_event.id)

    allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
    allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(job_id)

    current_iteration_value = 3
    total_iteration_value = 10
    loop_node_id = 95001
    meta_datas = {
      'workflow_id' => workflow.id,
      'node_id' => web_node.id,
      'source_type' => ticket.class.name,
      'source' => ticket.display_id,
      'next_event_id' => hidden_event.id,
      'node_data' => { key: 'value' }.to_json,
      'skip_next_iteration' => true,
      'loop_node_id' => loop_node_id,
      'current_iteration' => current_iteration_value,
      'total_iteration' => total_iteration_value
    }
    data_params = { 'metadata' => meta_datas, 'output' => {} }
    allow(Helpdesk::Ticket).to receive(:find_by).with(display_id: ticket.display_id, account_id: @account.id).and_return(ticket)

    @test_object.execute_special_event(data_params, response, event_response, :webrequest, wf_trigger_events)

    expect(Thread.current[:skip_next_iteration]).to be_truthy
    expect(ticket.instance_variable_get(:@loop_node_id)).to eq(loop_node_id)
    expect(ticket.instance_variable_get(:@current_iteration)).to eq(current_iteration_value)
    expect(ticket.instance_variable_get(:@total_iteration)).to eq(total_iteration_value)
  end
end

describe '#save_meta_infos' do
  let(:klass) { Class.new { include Workflow::ExecutionWorkerMethods } }
  let(:worker) { klass.new }
  let(:workflow) { double('Workflow') }

  before do
    stub_const('Helpdesk::Ticket', Class.new)
    stub_const('Itil::Change', Class.new)
    allow(worker).to receive(:construct_approval_meta)
  end
  after { Thread.current[:timer_node_resumption] = Thread.current[:approval_node_resumption] = Thread.current[:skip_next_iteration] = nil }

  it 'does not call construct_approval_meta if evaluate_on_obj is not Helpdesk::Ticket or Itil::Change' do
    fake_obj = double('NotTicketChange')
    allow(fake_obj).to receive(:instance_variable_get).with(:@next_iteration).and_return(nil)
    allow(fake_obj).to receive(:is_a?) { false } # Allow any arg
    allow(fake_obj).to receive(:class).and_return(String)
    worker.instance_variable_set(:@evaluate_on, fake_obj)
    expect(worker).not_to receive(:construct_approval_meta)
    worker.save_meta_infos(fake_obj, workflow)
  end

  it 'sets trigger_callback to false if timer_node_resumption or approval_node_resumption is set' do
    fake_obj = double('EvaluateOn')
    allow(fake_obj).to receive(:instance_variable_get).with(:@next_iteration).and_return(nil)
    allow(fake_obj).to receive(:is_a?) { false }
    allow(fake_obj).to receive(:class).and_return(Helpdesk::Ticket)
    worker.instance_variable_set(:@evaluate_on, fake_obj)
    Thread.current[:timer_node_resumption] = true
    expect(worker).to receive(:construct_approval_meta).with(fake_obj, false, 'EXECUTION_WORKER_METHODS')
    worker.save_meta_infos(fake_obj, workflow)
  end

  it 'sets trigger_callback to false if data_mismatch_exception is true' do
    fake_obj = double('EvaluateOn')
    allow(fake_obj).to receive(:instance_variable_get).with(:@next_iteration).and_return(false)
    allow(fake_obj).to receive(:is_a?) { false }
    allow(fake_obj).to receive(:class).and_return(Helpdesk::Ticket)
    worker.instance_variable_set(:@evaluate_on, fake_obj)
    expect(worker).to receive(:construct_approval_meta).with(fake_obj, false, 'EXECUTION_WORKER_METHODS')
    worker.save_meta_infos(fake_obj, workflow, true)
  end

  it 'sets trigger_callback to false if @next_iteration nil and skip_next_iteration not set' do
    fake_obj = double('EvaluateOn')
    allow(fake_obj).to receive(:instance_variable_get).with(:@next_iteration).and_return(nil)
    allow(fake_obj).to receive(:is_a?) { false }
    allow(fake_obj).to receive(:class).and_return(Helpdesk::Ticket)
    worker.instance_variable_set(:@evaluate_on, fake_obj)
    expect(worker).to receive(:construct_approval_meta).with(fake_obj, true, 'EXECUTION_WORKER_METHODS')
    worker.save_meta_infos(fake_obj, workflow)
  end

  it 'sets trigger_callback to true only if @next_iteration present and skip_next_iteration not set' do
    fake_obj = double('EvaluateOn')
    allow(fake_obj).to receive(:instance_variable_get).with(:@next_iteration).and_return(true)
    allow(fake_obj).to receive(:is_a?) { false }
    allow(fake_obj).to receive(:class).and_return(Helpdesk::Ticket)
    worker.instance_variable_set(:@evaluate_on, fake_obj)
    Thread.current[:skip_next_iteration] = nil
    expect(worker).to receive(:construct_approval_meta).with(fake_obj, true, 'EXECUTION_WORKER_METHODS')
    worker.save_meta_infos(fake_obj, workflow)
  end
end
