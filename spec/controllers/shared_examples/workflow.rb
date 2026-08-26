# frozen_string_literal: true
shared_examples_for :AutomatorActions do |slack_pagerduty: nil, asset_workflow: nil, ticket_workflow: nil, scheduled_workflow: false, associated_ci_condition:false, change_workflow: nil, itam_reader_node: false|
  include ItamSpecHelper
  include GroupHelper

  it 'should go to index page' do
      get :index, params: { workspace_id: Workspace.current.display_id }
      expect(response).to be_successful
    end

  it 'should create a workflow' do
    workflow_name = "created by #{Faker::Name.name}"
    post :create , format: :json, params: { name: workflow_name, description: Faker::Lorem.sentence(word_count: 3), workspace_id: Workspace.current.display_id }
    @account.all_workflows.send(workflows_type).find_by(name: workflow_name).should_not be_nil
  end

  it 'should create a workflow and push event to Interstellar' do
    allow(Rails.env).to receive(:production?).and_return(true)
    allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
    key = Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }
    BaseRedis.remove_key(key)
    Sidekiq::Worker.clear_all
    workflow_name = "created by #{Faker::Name.name}"
    post :create , format: :json, params: { name: workflow_name, description: Faker::Lorem.sentence(word_count: 3), workspace_id: Workspace.current.display_id}
    @account.all_workflows.send(workflows_type).find_by(name: workflow_name).should_not be_nil
    expect(Sidekiq::Queues.jobs_by_worker['Interstellar::CustomEventsWorker'].first['args'].first['workflow']).to eq(true)
    expect((BaseRedis.get_expiry(key) != -1)).to be_truthy
    expect(BaseRedis.get_key(key).to_i).to eq(2**FreshmarketerConcern::FM_EVENT_MAPPINGS['workflow'])
  end

  it 'should update a workflow' do
    workflow_name = "updated by #{Faker::Name.name}"
    put :update , format: :json, params: { id: @workflow1.id, workspace_id: Workspace.current.display_id, name: workflow_name, description: Faker::Lorem.sentence(word_count: 3), token: @workflow1.updated_at.to_i}
    @account.all_workflows.send(workflows_type).find_by(name: workflow_name).should_not be_nil
  end

  it 'should create first event' do
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                  token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    JSON.parse(response.body)['status'].should be true
    flow = {}
    @workflow1.reload
    @workflow1.events.first.flow.should be_eql(flow)
    @workflow1.events.first.wf_node.should be_eql(1)
    @workflow1.events.first.label.should be_eql('First event')
    @workflow1.additional_config[1][:c].should be_eql(1)
    @workflow1.additional_config[1][:r].should be_eql(1)
  end

  it 'should  not create event' do
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20011 => {c: '2', r: '1'}, 40011 => {c: '3', r: '1' } },
      events: [{
        wf_node: 10, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20011, 20011 => { 1 => 40011 } }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20011, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40011, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] ),
          action_hash(40012, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:low] )
        ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    put :event, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'event', wf_node: 2, prev_stage_id: 10, prev_node: {id: 20011}, next_node: {id: 40011},
                data: {name: "#{module_name}_type", operator: 'is', value: 'Service Request'}.to_json, c: 5, r: 1}
    JSON.parse(response.body)['status'].should be false
  end

  it 'should create condition' do
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                  token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    @workflow1.reload
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 20001, label: 'First condition', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                  token: @workflow1.updated_at.to_i, data: {'any' => [{'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}]}.to_json}
    JSON.parse(response.body)['status'].should be true
    flow = { 1 => 20001 }
    @workflow1.reload
    @workflow1.events.first.flow.should be_eql(flow)
    @workflow1.events.first.nodes.first.wf_node.should be_eql(20001)
    @workflow1.events.first.nodes.first.label.should be_eql('First condition')
    @workflow1.additional_config[20001][:c].should be_eql(2)
    @workflow1.additional_config[20001][:r].should be_eql(1)
  end

  it 'should create action' do
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                  token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    @workflow1.reload
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                  token: @workflow1.updated_at.to_i, data: {actions: [{ name: 'priority', value: '4'} ]}.to_json}
    JSON.parse(response.body)['status'].should be true
    flow = { 1 => 40001}
    @workflow1.events.first.flow.should be_eql(flow)
    @workflow1.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
  end

  it 'should raise exception if data not present' do
    allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                         token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    @workflow1.reload
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                                        token: @workflow1.updated_at.to_i}
    expect(response.status).to be_eql(400)
    expect(JSON.parse(response.body)['message']).to be_eql('DATA_CANNOT_BE_EMPTY')
  end

  it 'should create condition when api v1 is deprecated' do
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                         token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    @workflow1.reload
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 20001, label: 'First condition', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                                        token: @workflow1.updated_at.to_i, data: {'any' => [{'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}]}.to_json}
    expect(JSON.parse(response.body)['status']).to be_eql(true)
    flow = { 1 => 20001 }
    @workflow1.reload
    expect(@workflow1.events.first.flow).to be_eql(flow)
    expect(@workflow1.events.first.nodes.first.wf_node).to be_eql(20001)
    expect(@workflow1.events.first.nodes.first.label).to be_eql('First condition')
    expect(@workflow1.additional_config[20001][:c]).to be_eql(2)
    expect(@workflow1.additional_config[20001][:r]).to be_eql(1)
  end

  it 'should not create action v1 - url for users who dont use v1 with erm enable' do
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                         token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    @workflow1.reload
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                                        token: @workflow1.updated_at.to_i, data: {actions: [{ name: 'trigger_webhook', url: 'lighthouse.com/itil/problems'} ]}.to_json}
    expect(JSON.parse(response.body)['status']).to be_eql(false)
    flow = { 1 => 40001}
    expect(@workflow1.events.first.flow).to_not be_eql(flow)
    expect(@workflow1.events.first.nodes.find_by(wf_node: 40001)).to be_nil
  end

  it 'should create action v1 - url for users who dont use v1 with erm disable' do
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(false)
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                         token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    @workflow1.reload
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                                        token: @workflow1.updated_at.to_i, data: {actions: [{ name: 'trigger_webhook', url: 'lighthouse.com/itil/problems'} ]}.to_json}
    expect(JSON.parse(response.body)['status']).to be_eql(true)
    flow = { 1 => 40001}
    expect(@workflow1.events.first.flow).to be_eql(flow)
    expect(@workflow1.events.first.nodes.find_by(wf_node: 40001)).to_not be_nil
  end

  it 'should test create action v2 - url for users who dont use v1' do
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                         token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    @workflow1.reload
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                                        token: @workflow1.updated_at.to_i, data: {actions: [{ name: 'trigger_webhook', url: 'lighthouse.com/version_check'} ]}.to_json}
    expect(JSON.parse(response.body)['status']).to be_eql(true)
    flow = { 1 => 40001}
    expect(@workflow1.events.first.flow).to be_eql(flow)
    expect(@workflow1.events.first.nodes.find_by(wf_node: 40001)).to_not be_nil
  end

  it 'should test create action v1 - url for users who use v1' do
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                         token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
    @workflow1.reload
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                                        token: @workflow1.updated_at.to_i, data: {actions: [{ name: 'trigger_webhook', url: 'lighthouse.com/itil/problems'} ]}.to_json}
    expect(JSON.parse(response.body)['status']).to be_eql(true)
    flow = { 1 => 40001}
    expect(@workflow1.events.first.flow).to be_eql(flow)
    expect(@workflow1.events.first.nodes.find_by(wf_node: 40001)).to_not be_nil
  end

  it 'should test create action v2 - url for users who use v1' do
    @workflow1.reload
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                           token: @workflow1.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}

    @workflow1.reload
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(false)
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
    put :node, format: :json, params: { id: @workflow1.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                                        token: @workflow1.updated_at.to_i, data: {actions: [{ name: 'trigger_webhook', url: 'lighthouse.com/version_check'} ]}.to_json}
    expect(JSON.parse(response.body)['status']).to be_eql(true)
    flow = { 1 => 40001}
    expect(@workflow1.events.first.flow).to be_eql(flow)
    expect(@workflow1.events.first.nodes.find_by(wf_node: 40001)).to_not be_nil
  end

  it 'should not render edit' do
    allow(controller).to receive(:edit_access_disabled?).and_return(true)
    get :edit, params: { id: @workflow1.id }
  end

  it 'should check by name' do
    get :check_name, format: :json, params: { id: @workflow1.id }
  end

  unless slack_pagerduty == false
    it 'should create workflow automator for slack' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 1, workspace_id: Workspace.current.display_id })
      install_slack
      post :create_slack_v2_workflow, format: :json, params: { id: @workflow1.id }
      @slack_app.destroy
      JSON.parse(response.body)['status'].should be true
      flow = { 1 => 20001, 20001 => { 1 => 40001 } }
      @workflow1.events.first.flow.should be_eql(flow)
      @workflow1.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
    end

    it 'should not create workflow automator for slack' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 1})
      allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)
      post :create_slack_v2_workflow, format: :json, params: { id: @workflow1.id }
      JSON.parse(response.body)['status'].should be false
      allow_any_instance_of(Account).to receive(:installed_app_data).and_return(nil)
      @workflow1.destroy
    end

    it 'should create workflow automator for pagerduty' do
      @workflow1 = create_workflow({account_id: @account.id, module_id: 1})
      post :create_pagerduty_workflow, format: :json, params: { id: @workflow1.id }
      JSON.parse(response.body)['status'].should  be true
      flow = { 1 => 20001, 20001 => { 1 => 40001 } }
      @workflow1.events.first.flow.should be_eql(flow)
      @workflow1.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
    end

    it 'should create not workflow automator for pagerduty' do
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:get_pagerduty_config).and_return(nil)
      workflow1 = create_workflow({account_id: @account.id, module_id: 1})
      post :create_pagerduty_workflow, format: :json, params: { id: workflow1.id }
      JSON.parse(response.body)['status'].should  be false
      workflow1.destroy
    end

  end

  it 'should create event in between' do
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20011 => {c: '2', r: '1'}, 40011 => {c: '3', r: '1' } },
      events: [{
        wf_node: 10, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20011, 20011 => { 1 => 40011 } }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20011, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40011, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] ),
          action_hash(40012, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:low] )
        ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    put :event, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, label: 'event', wf_node: 2, prev_stage_id: 10, prev_node: {id: 40011}, next_node: {id: 40012},
                data: {name: "#{module_name}_type", operator: 'is', value: 'Service Request'}.to_json, c: 5, r: 1}
    JSON.parse(response.body)['status'].should be true
  end

  it 'should delete multiple events' do
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
      status: Workflow::STATES[:draft], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20011 => {c: '2', r: '1'}, 40011 => {c: '3', r: '1' } },
      events: [{
        wf_node: 10, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20011, 20011 => { 1 => 40011 } }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20011, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40011, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
      },
      {
        wf_node: 11, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20012, 20012 => { 1 => 40012 } }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20012, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40012, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
      ]}]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    put :delete_event, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 10, prev_node: {id: 40011}, d_events: [11]}
    JSON.parse(response.body)['status'].should be true
  end

  it 'should delete event with branch-2' do
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
      status: Workflow::STATES[:draft], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20011 => {c: '2', r: '1'}, 40011 => {c: '3', r: '1' } },
      events: [{
        wf_node: 10, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 10 => 20011, 20011 => { 10 => 40011 }, 40011 => 11 }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20011, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40011, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
      },
      {
        wf_node: 11, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 11 => {1 => 20012}, 20012 => { 1 => 40012 }, 40012 => 12, }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20012, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40012, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
      ]}, {
        wf_node: 12, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 12 => 20013, 20013 => { 1 => 40013 } }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20013, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40013, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
      ]}]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    put :delete_event, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 11, prev_node: {id: 40011},  prev_stage_id: 10 , branch: 1}
    JSON.parse(response.body)['status'].should be true
  end

  it 'should delete event with branch' do
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
      status: Workflow::STATES[:draft], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20011 => {c: '2', r: '1'}, 40011 => {c: '3', r: '1' } },
      events: [{
        wf_node: 10, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 10 => 20011, 20011 => { 10 => 40011 }, 40011 => 11 }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20011, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40011, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
      },
      {
        wf_node: 11, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 11 => 20012, 20012 => { 1 => 40012 }, 40012 => 12, }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20012, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40012, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
      ]}, {
        wf_node: 12, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 12 => 20013, 20013 => { 1 => 40013 } }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20013, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
          action_hash(40013, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
      ]}]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    put :delete_event, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 11, prev_node: {id: 40011},  prev_stage_id: 10 , branch: 1}
    JSON.parse(response.body)['status'].should be true
  end

  it 'should toggle condition' do
    workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:draft], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20011 => {c: '2', r: '1'}, 40011 => {c: '3', r: '1' } },
        events: [{
        wf_node: 10, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20011, 20011 => { 1 => 40011, 0 => 40012 } }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
            filter_hash(20011, :any, 'ticket', 'tag_names', 'is_empty', '', Faker::Lorem.sentence(word_count: 1)),
            action_hash(40011, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] ),
            action_hash(40012, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:low] )
            ]
        }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    put :toggle_condition, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 20011, stage_id: 10}
    JSON.parse(response.body)['status'].should be true
  end

  it 'should create condition in between condition and action' do
    @workflow_with_first_cond.reload
    put :node, format: :json, params: { id: @workflow_with_first_cond.id, wf_node: 20002, label: 'second condition', stage_id: 1, c: 3, r: 1,
                  token: @workflow_with_first_cond.updated_at.to_i, prev_node: {id: 20001, condition: 1}, next_node: {id: 40001, condition: 1},
                  data: {actions: [{ name: 'priority', value: '4'} ], 'any' => [{'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}]}.to_json}
    JSON.parse(response.body)['status'].should be true
    flow = { 1 => 20001, 20001 => { 1 => 20002}, 20002 => { 1 => 40001 }}
    @workflow_with_first_cond.events.first.flow.should be_eql(flow)
    @workflow_with_first_cond.events.first.nodes.find_by(wf_node: 20002).should_not be_nil
  end

  it 'should not delete condition' do
    @workflow_with_first_cond.reload
    allow(controller).to receive(:deletion_valid?).and_return(false)
    put :delete_node, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, wf_node: 20001, stage_id: 1, prev_node: {id: 1}}
    JSON.parse(response.body)['status'].should be false
  end

  it 'should delete not condition in active mode' do
    @workflow_with_first_cond.reload
    put :delete_node, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, wf_node: 20001, stage_id: 1, prev_node: {id: 1}}
    JSON.parse(response.body)['status'].should be false
  end

  it 'should delete condition in draft mode' do
    @workflow_with_first_cond.reload
    @workflow_with_first_cond.status = Workflow::STATES[:draft]
    @workflow_with_first_cond.save
    @workflow_with_first_cond.reload
    put :delete_node, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, wf_node: 20001, stage_id: 1, prev_node: {id: 1}}
    JSON.parse(response.body)['status'].should be true
    @workflow_with_first_cond.events.first.nodes.find_by(wf_node: 20001).should be_nil
  end

  it 'should delete action' do
    @workflow_with_first_cond.reload
    @workflow_with_first_cond.status = Workflow::STATES[:draft]
    @workflow_with_first_cond.save
    @workflow_with_first_cond.reload
    put :delete_node, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, wf_node: 40001, stage_id: 1, prev_node: {id: 20001, condition: 1}}
    JSON.parse(response.body)['status'].should be true
    @workflow_with_first_cond.events.first.nodes.find_by(wf_node: 40001).should be_nil
    @workflow_with_first_cond.events.first.flow.should be_eql({1 => 20001})
  end

  it 'should get event info' do
    get :node_info, format: :json, params: { id: @workflow_with_first_cond.id, wf_node: 1}
    JSON.parse(response.body)['item']['wf_node'].should be_eql(1)
    JSON.parse(response.body)['status'].should be true
  end

  it 'should get node info' do
    @workflow_with_first_cond.reload
    get :node_info, format: :json, params: { id: @workflow_with_first_cond.id, wf_node: 20001, stage_id: 1}
    JSON.parse(response.body)['item']['wf_node'].should be_eql(20001)
    JSON.parse(response.body)['status'].should be true
  end

  it 'should create action after condition' do
    workflow_hash = {
      name: 'Set impact as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20051 => { c: '2', r: '1'}, 40051 => { c: '3', r: '1' } },
      events: [{
                wf_node: 3, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                flow: { 1 => 20051, 20051 => { 1 => 40051 } }, label: 'State changed',
                nodes: [
                    filter_hash(20051, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request'),
                    action_hash(40051, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                ]
              }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    workflow.events.find_by(wf_node: 3).nodes.find_by(wf_node: 40051).should_not be_nil
    workflow.events.find_by(wf_node: 3).flow.should be_eql({1 => 20051, 20051 => {1 => 40051}})
  end

  it 'should create event after action in the end' do
    @workflow_with_first_cond.reload
    @workflow_with_first_cond.status = Workflow::STATES[:draft]
    @workflow_with_first_cond.save
    @workflow_with_first_cond.reload
    put :event, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, label: 'event', wf_node: 2, prev_stage_id: 1, prev_node: {id: 40001},
                data: {'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}.to_json, c: 5, r: 1}
    @workflow_with_first_cond.reload
    JSON.parse(response.body)['status'].should be true
    @workflow_with_first_cond.events.find_by(wf_node: 2).should_not be_nil
    @workflow_with_first_cond.events.find_by(wf_node: 1).flow.should be_eql({1 => 20001, 20001 => {1 => 40001}, 40001 => 2})
  end

  it 'should delete action causing an invalid connection' do
    @workflow_with_first_cond.reload
    @workflow_with_first_cond.status = Workflow::STATES[:draft]
    @workflow_with_first_cond.save
    @workflow_with_first_cond.reload
    put :delete_node, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, wf_node: 40001, stage_id: 1, prev_node: {id: 20001, condition: 1}}
    JSON.parse(response.body)['status'].should be true
    @workflow_with_first_cond.events.first.nodes.find_by(wf_node: 40001).should be_nil
  end

  # it "should delete condition causing an invalid connection between events" do
  #   @workflow_with_first_cond.reload
  #   put :delete_node, { :format => :json , :id => @workflow_with_first_cond.id, :token => @workflow_with_first_cond.updated_at.to_i, :wf_node => 20001, :stage_id => 1, :prev_node => {:id => 1}}
  #   JSON.parse(response.body)["status"].should be true
  #   @workflow_with_first_cond.events.first.nodes.find_by(wf_node: 20001).should be_nil
  # end

  if scheduled_workflow == false
    it 'should create condition after second event' do
      @workflow_with_two_events.reload
      put :node, format: :json, params: { id: @workflow_with_two_events.id, token: @workflow_with_two_events.updated_at.to_i, label: 'condition', wf_node: 20002, stage_id: 2, prev_node: {id: 2},
                                          data: {'any' => [{'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}]}.to_json, c: 6, r: 1}
      JSON.parse(response.body)['status'].should be true
      @workflow_with_two_events.events.second.nodes.find_by(wf_node: 20002).should_not be_nil
      @workflow_with_two_events.events.find_by(wf_node: 2).flow.should be_eql({2 => 20002})
    end

    it 'should create action in between invalid events' do
      @workflow_with_two_events.reload
      @workflow_with_two_events.events.first.nodes.destroy_all
      event = @workflow_with_two_events.events.first
      event.flow = {1 => 2}
      event.save
      event.reload
      @workflow_with_two_events.reload

      put :node, format: :json, params: { id: @workflow_with_two_events.id, token: @workflow_with_two_events.updated_at.to_i, label: 'action', wf_node: 40001, stage_id: 1, prev_node: {id: 1}, next_node: {id: 2},
                                          data: {'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}.to_json, c: 2, r: 1}
      JSON.parse(response.body)['status'].should be true
      @workflow_with_two_events.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
      @workflow_with_two_events.events.find_by(wf_node: 1).flow.should be_eql({1 => 40001, 40001 => 2})
    end
  end

  # it "should create action for condition false flow" do
  #   @workflow_with_first_cond.reload
  #   put :node, { :format => :json , :id => @workflow_with_first_cond.id, :token => @workflow_with_first_cond.updated_at.to_i, :label => "action", :wf_node => 40003, :stage_id => 1, :prev_node => {:id => 20001, :condition => 0},
  #                 :data => {:actions => [ {:name => "send_approval_mail", :value => "1734"}]}.to_json, :c => 6, :r => 2, :type => "approval" }
  #   JSON.parse(response.body)["status"].should be true
  #   @workflow_with_first_cond.events.second.nodes.find_by(wf_node: 40003).should_not be_nil
  #   @workflow_with_first_cond.events.find_by(wf_node: 2).flow.should be_eql({2 => 20001, 20001 => { 1 => 40002, 0 => 40003 }})
  # end

  it 'should not delete an intermediate event' do
    @workflow_with_first_cond.reload
    put :event, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, label: 'event', wf_node: 2, prev_stage_id: 1, prev_node: {id: 40001},
              data: {'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}.to_json, c: 5, r: 1}
    allow(controller).to receive(:deletion_valid?).and_return(false)
    put :delete_event, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, wf_node: 2, prev_stage_id: 1, prev_node: {id: 40001}}
    JSON.parse(response.body)['status'].should be false
  end

  it 'should delete an intermediate event' do
    @workflow_with_first_cond.reload
    @workflow_with_first_cond.status = Workflow::STATES[:draft]
    @workflow_with_first_cond.save
    @workflow_with_first_cond.reload
    put :event, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, label: 'event', wf_node: 2, prev_stage_id: 1, prev_node: {id: 40001},
              data: {'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}.to_json, c: 5, r: 1}
    controller.instance_variable_set(:@prev_node, nil)
    controller.instance_variable_set(:@next_node, nil)
    controller.instance_variable_set(:@event, nil)
    controller.instance_variable_set(:@node, nil)
    @workflow_with_first_cond.reload
    updated_at = @workflow_with_first_cond.updated_at
    put :delete_event, format: :json, params: { id: @workflow_with_first_cond.id, token: updated_at.to_i, wf_node: 2, prev_stage_id: 1, prev_node: {id: 40001}}
    JSON.parse(response.body)['status'].should be true
    @workflow_with_first_cond.events.find_by(wf_node: 2).should be_nil
  end

  it 'should delete a condition with branch'  do
    workflow = create_workflow({account_id: @account.id, module_id: 1})
    put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'Ticket is raised', c: 1, r: 1,
                  token: workflow.updated_at.to_i, data: {events: [{name: 'ticket_action', value: 'create'}]}.to_json}
    put :node, format: :json, params: { id: workflow.id, wf_node: 20001, label: 'First condition', stage_id: 1, c: 2, r: 1, prev_node: {id: 1},
                  token: workflow.updated_at.to_i, data: {any: [{name: 'ticket_type', operator: 'is', value: 'Incident'}]}.to_json}
    put :node, format: :json, params: { id: workflow.id, wf_node: 40001, label: 'First action', stage_id: 1, c: 4, r: 1, prev_node: {id: 20001, condition: 1},
                  token: workflow.updated_at.to_i, data: {actions: [{ name: 'priority', value: '1'} ], any: [{name: 'ticket_type', operator: 'is', value: 'Incident'}]}.to_json}
    put :delete_node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 20001, stage_id: 1, toggle: true, prev_node: {id: 40001}}
  end

  it 'should delete a webrequest v1 - url for users who use v1 node' do
    allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
    allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
    put :event, format: :json, params: { id: @webreq_workflow.id, wf_node: 1, label: Faker::Lorem.sentence, c: 1, r: 1,
                                         token: @webreq_workflow.updated_at.to_i, data: {events: [{name: "#{module_name}_type", value: 'Service Request'}]}.to_json}
    @webreq_workflow.reload
    put :node, format: :json, params: { label: Faker::Lorem.sentence, wf_node: 55001, c: 2, r: 1, token: @webreq_workflow.updated_at.to_i,
                                        data:{ request_type: 1, url: "fs.com/itil/problems", authentication: { auth_type: 2, username: Faker::Internet.email, password: Faker::Internet.password}.to_json, title: Faker::Lorem.sentence, label_id: 1}.to_json,
                                        stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @webreq_workflow.id}
    @webreq_workflow.reload
    put :delete_node, format: :json, params: { id: @webreq_workflow.id, token: @webreq_workflow.updated_at.to_i, wf_node: 55001, stage_id: 1, prev_node: {id: 1}}
    expect(JSON.parse(response.body)['status']).to be_eql(true)
    expect(@webreq_workflow.events.find_by(wf_node: 2)).to be_nil
  end

  if(!asset_workflow)

    it 'should show workflow' do
      @workflow1.reload
      get :show, format: :html, params: { id: @workflow1.id, workspace_id: Workspace.current.display_id }
      response.body.should =~ /#{I18n.t('admin.workflow.delete_workflow')}/
    end

    it 'should render edit' do
      get :edit, params: { id: @workflow_with_first_cond.id, workspace_id: Workspace.current.display_id}
      response.status.should eql(200)
    end

    it 'should not create a reader with more than 10 filters' do
      @workflow_with_first_cond.reload
      reader_condition = []
      reader_filter = { name: :freshagents1, operator: :is, parent_value: :problem_fields, value: :owner_id}
      for _i in 0..10
        reader_condition << reader_filter
      end
      put :node, format: :json, params: { id: @workflow_with_first_cond.id, label: "Read from fresh lookup - #{module_name}", wf_node: 60001, c: 4, r: 1, token: @workflow_with_first_cond.updated_at.to_i,
                   stage_id:1, prev_node:{id:40001}, prev_stage_id: 'NaN', data: { all: reader_condition, evaluate_on: 1072, order_by: :asc, sort_by: :created_at, label_id: 1}.to_json}
      JSON.parse(response.body)['status'].should be false
      flow = {1 => 20001, 20001 => {1 => 40001}, 40001 => 60001}
      @workflow_with_first_cond.reload
      @workflow_with_first_cond.events.first.flow.should_not be_eql(flow)
      @workflow_with_first_cond.events.first.nodes.find_by(wf_node: 60001).should be_nil
    end

    it 'should not create a reader with more than 10 filters - nested_rules' do
      @workflow_with_first_cond.reload
      reader_filter = { name: :freshagents1, operator: :is, parent_value: :problem_fields, value: :owner_id, nested_rules:[{name: :sub_category, value:2, column_name: :sub_category}]}
      reader_condition = []
      # EAch nested field has two levels, so we should not be able to use more than 5 such fields
      for _i in 0..6
        reader_condition << reader_filter
      end
      put :node, format: :json, params: { id: @workflow_with_first_cond.id, label: "Read from fresh lookup - #{module_name}", wf_node: 60001, c: 4, r: 1, token: @workflow_with_first_cond.updated_at.to_i,
                   stage_id:1, prev_node:{id:40001}, prev_stage_id: 'NaN', data: { all: reader_condition, evaluate_on: 1072, order_by: :asc, sort_by: :created_at, label_id: 1}.to_json}
      JSON.parse(response.body)['status'].should be false
      flow = {1 => 20001, 20001 => {1 => 40001}, 40001 => 60001}
      @workflow_with_first_cond.reload
      @workflow_with_first_cond.events.first.flow.should_not be_eql(flow)
      @workflow_with_first_cond.events.first.nodes.find_by(wf_node: 60001).should be_nil
    end

    it 'should create a reader with blank reader condition' do
      @workflow_with_first_cond.reload
      put :node, format: :json, params: { id: @workflow_with_first_cond.id, label: "Read from fresh lookup - #{module_name}", wf_node: 60001, c: 4, r: 1, token: @workflow_with_first_cond.updated_at.to_i,
                   stage_id:1, prev_node:{id:40001}, prev_stage_id: 'NaN', data: { all: {}, evaluate_on: 1072, order_by: :asc, sort_by: :created_at, label_id: 1}.to_json}
      JSON.parse(response.body)['status'].should be true
    end

    it 'should create a reader with lookup and static filters' do
      @workflow_with_first_cond.reload
      put :node, format: :json, params: { id: @workflow_with_first_cond.id, label: "Read from fresh lookup - #{module_name}", wf_node: 60001, c: 4, r: 1, token: @workflow_with_first_cond.updated_at.to_i,
                   stage_id:1, prev_node:{id:40001}, prev_stage_id: 'NaN', data: { all: [{ name: :freshagents1, operator: :is, parent_value: :problem_fields, value: :owner_id},
                   { name: :freshagents1, operator: :is, value: "#{@account.agents.first.user_id}", lookup_type: :owner_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.users.last.id}", lookup_type: :requester_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.departments.last.id}", lookup_type: :department_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.config_items.last.id}", lookup_type: :asset },
                   { name: :freshagents1, operator: :is, value: "#{@account.catalog_items.last.id}", lookup_type: :requested_catalog_items},
                   { name: :freshagents1, operator: :is, value: "#{@account.groups.last.id}", lookup_type: :group_id}], evaluate_on: 1072, order_by: :asc, sort_by: :created_at, label_id: 1}.to_json}
      JSON.parse(response.body)['status'].should be true
      flow = {1 => 20001, 20001 => {1 => 40001}, 40001 => 60001}
      @workflow_with_first_cond.reload
      @workflow_with_first_cond.events.first.flow.should be_eql(flow)
      @workflow_with_first_cond.events.first.nodes.find_by(wf_node: 60001).should_not be_nil
    end

    it 'should get node data - reader with meta values' do
      @workflow_with_first_cond.reload
      put :node, format: :json, params: { id: @workflow_with_first_cond.id, label: "Read from fresh lookup - #{module_name}", wf_node: 60001, c: 4, r: 1, token: @workflow_with_first_cond.updated_at.to_i,
                   stage_id:1, prev_node:{id:40001}, prev_stage_id: 'NaN', data: { all: [{ name: :freshagents1, operator: :is, parent_value: :problem_fields, value: :owner_id},
                   { name: :freshagents1, operator: :is, value: "#{@account.agents.first.user_id}", lookup_type: :owner_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.users.last.id}", lookup_type: :requester_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.departments.last.id}", lookup_type: :department_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.config_items.last.id}", lookup_type: :asset },
                   { name: :freshagents1, operator: :is, value: "#{@account.catalog_items.last.id}", lookup_type: :requested_catalog_items},
                   { name: :freshagents1, operator: :is, value: "#{@account.groups.last.id}", lookup_type: :group_id}], evaluate_on: 1072, order_by: :asc, sort_by: :created_at, label_id: 1}.to_json}
      @workflow_with_first_cond.reload
      get :nodes_data, format: :json, params: { id: @workflow_with_first_cond.id }
      JSON.parse(response.body)['status'].should be nil
    end

    it 'should get node info - reader with meta values' do
      @workflow_with_first_cond.reload
      put :node, format: :json, params: { id: @workflow_with_first_cond.id, label: "Read from fresh lookup - #{module_name}", wf_node: 60001, c: 4, r: 1, token: @workflow_with_first_cond.updated_at.to_i,
                   stage_id:1, prev_node:{id:40001}, prev_stage_id: 'NaN', data: { all: [{ name: :freshagents1, operator: :is, parent_value: :problem_fields, value: :owner_id},
                   { name: :freshagents1, operator: :is, value: "#{@account.agents.first.user_id}", lookup_type: :owner_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.users.last.id}", lookup_type: :requester_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.departments.last.id}", lookup_type: :department_id },
                   { name: :freshagents1, operator: :is, value: "#{@account.config_items.last.id}", lookup_type: :asset },
                   { name: :freshagents1, operator: :is, value: "#{@account.catalog_items.last.id}", lookup_type: :requested_catalog_items},
                   { name: :freshagents1, operator: :is, value: "#{@account.groups.last.id}", lookup_type: :group_id}], evaluate_on: 1072, order_by: :asc, sort_by: :created_at, label_id: 1}.to_json}
      @workflow_with_first_cond.reload
      get :node_info, format: :json, params: { id: @workflow_with_first_cond.id, wf_node: 60001, stage_id: 1 }
      JSON.parse(response.body)['item']['wf_node'].should be_eql(60001)
      JSON.parse(response.body)['status'].should be true
    end

    it 'should delete reader' do
      config_item = Account.current.config_items.last
      workflow_hash = {
        name: 'Set impact as high when', description: 'attachments testing',
        status: Workflow::STATES[:draft], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 20001 => { c: '2', r: '2'}, 40001 => { c: '3', r: '2' } },
        events: [{
                     wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'update']},
                     flow: {1 => 60001, 60001 => 40001}, label: 'State impact',
                     nodes: [
                          reader_hash(60001, :all, 'asset_fields', 'asset fields', 'display_id', 'is', config_item.display_id, 'assets', '1'),
                          action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
                 }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      put :delete_node, format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i, wf_node: 60001, stage_id: 1, prev_node: { id: 1 }, next_node: { id: 'NaN' } }
      JSON.parse(response.body)['status'].should be true
      workflow.events.first.nodes.find_by(wf_node: 60001).should be_nil
    end

    it 'should not create a special approval node' do
        @workflow_with_first_cond.reload
        put :create_special_node, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, label: 'Sample', wf_node: 40002,
          data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'approval_status', from: '--', to: '--'}]}.to_json,
          stage_id: 1, prev_node: {id: '40001'}, r: 1, c: 4, type: 'approval', m_nodes: 1,
          hidden_stage: {wf_node: 2, label: 'approval', flow: 'prev', cond: 1,
          data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'approval_status', from: '--', to: '--'}]}.to_json}}
        JSON.parse(response.body)['status'].should be false
      end

    it 'should create a special approval node' do
      @workflow_with_first_cond.status = Workflow::STATES[:draft]
      @workflow_with_first_cond.save
      @workflow_with_first_cond.reload
      put :create_special_node, format: :json, params: { id: @workflow_with_first_cond.id,  token: @workflow_with_first_cond.updated_at.to_i, label: 'Sample', wf_node: 40002,
        data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'approval_status', from: '--', to: '--'}]}.to_json,
        stage_id: 1, prev_node: {id: '40001'}, r: 1, c: 4, type: 'approval',
        hidden_stage: {wf_node: 2, label: 'approval', flow: 'prev', cond: 1,
        data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'approval_status', from: '--', to: '--'}]}.to_json}}
      JSON.parse(response.body)['status'].should be true
      @workflow_with_first_cond.events.find_by(wf_node: 1).flow.should be_eql({1 => 20001, 20001 => {1 => 40001}, 40001 => 2})
      @workflow_with_first_cond.events.find_by(wf_node: 2).flow.should be_eql({2 => {1 => 40002}})

      # "should show the approval event"
      @workflow_with_first_cond.nodes.each do |node|
        node.additional_config = {} if node.additional_config.blank?
        node.save!(validate: false)
      end
      @workflow_with_first_cond.nodes.reload
      @workflow_with_first_cond.reload
      get :show, format: :html, params: { id: @workflow_with_first_cond.id}
      response.body.should =~ /#{I18n.t('admin.workflow.delete_workflow')}/

      # "should not delete a special approval node"
      @workflow_with_first_cond.reload
      put :delete_special_node, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, wf_node: 40002, stage_id: 1, prev_node: {id: 40001}}
      JSON.parse(response.body)['status'].should be false

      # "should delete a special approval node"
      @workflow_with_first_cond.status = Workflow::STATES[:draft]
      @workflow_with_first_cond.save
      @workflow_with_first_cond.reload
      put :delete_special_node, format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i, wf_node: 40002, stage_id: 1, prev_node: {id: 40001}, hidden_stage: { wf_node: 2, flow: 'prev'}}
      JSON.parse(response.body)['status'].should be true
      @workflow_with_first_cond.reload
      @workflow_with_first_cond.events.find_by(wf_node: 2).should be_nil
    end

  end

  it 'should publish a workflow' do
    @workflow_with_first_cond.reload
    put :publish , format: :json, params: { id: @workflow_with_first_cond.id, token: @workflow_with_first_cond.updated_at.to_i}
    position = @account.all_workflows.send(workflows_type).maximum(:position)
    @workflow_with_first_cond.reload
    @workflow_with_first_cond.status.should be_eql(Workflow::STATES[:active])
    @workflow_with_first_cond.position.should be_eql(position)
  end

  it 'should deactivate and activate a workflow' do
    put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:inactive]}, id: @workflow_with_first_cond.id}
    @account.all_workflows.send(workflows_type).find_by(id: @workflow_with_first_cond.id).status.should be_eql(Workflow::STATES[:inactive])
    put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:active]}, id: @workflow_with_first_cond.id}
    @account.all_workflows.send(workflows_type).find_by(id: @workflow_with_first_cond.id).status.should be_eql(Workflow::STATES[:active])
  end

  it 'when rfc is enabled, should be able to create a event with private note' do
    @workflow1.reload
    @account.features.request_for_change.create
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Private note event', c: 1, r: 1,
                  token: @workflow1.updated_at.to_i, data: {events: [{name: 'note_type', value: 'private'}]}.to_json}
    @workflow1.reload
    @workflow1.events.first.wf_node.should be_eql(1)
    @workflow1.events.first.label.should be_eql('Private note event')
    @workflow1.events.first.data[:events][0][:name].should be_eql('note_type')
    @workflow1.events.first.data[:events][0][:value].should be_eql('private')
    @workflow1.additional_config[1][:c].should be_eql(1)
    @workflow1.additional_config[1][:r].should be_eql(1)
    @account.features.request_for_change.destroy
  end

  it 'when rfc is enabled, should be able to create a event with public note' do
    @workflow1.reload
    @account.features.request_for_change.create
    put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'Public note event', c: 1, r: 1,
                  token: @workflow1.updated_at.to_i, data: {events: [{name: 'note_type', value: 'public'}]}.to_json}
    @workflow1.reload
    @workflow1.events.first.wf_node.should be_eql(1)
    @workflow1.events.first.label.should be_eql('Public note event')
    @workflow1.events.first.data[:events][0][:name].should be_eql('note_type')
    @workflow1.events.first.data[:events][0][:value].should be_eql('public')
    @workflow1.additional_config[1][:c].should be_eql(1)
    @workflow1.additional_config[1][:r].should be_eql(1)
    @account.features.request_for_change.destroy
  end

  it 'should destroy workflow' do
    id = @workflow1.id
    delete :destroy, format: :json, params: { id: @workflow1.id }
    @account.all_workflows.send(workflows_type).find_by(id: id).should be_nil
  end

  describe '#reorder' do
    context 'when the format is html' do
      it 'should reorder' do
        3.times { send(:create_workflow, {account_id: @account.id, module_id: %w(ticket problem change).include?(module_name) ? Workflow::WF_MODULES_LIST[module_name] : (module_name.eql?('application_user') ? Workflow::WF_MODULES_LIST['applicationuser'] : Workflow::WF_MODULES_LIST['release'])}) }
        request_params = @params || {}
        # Align with WorkflowsController#scoper (workspace + workflow-type chain + .latest), not @account.all_workflows.
        wf_type = (request_params[:workflow_type].presence || Workflow::Constants::EVENT_BASED_WF_TYPE).to_s
        workflow_type_scoper = Workflow::Constants::WORKFLOW_TYPE_SCOPER_MAPPING[wf_type] ||
          Workflow::Constants::WORKFLOW_TYPE_SCOPER_MAPPING[Workflow::Constants::EVENT_BASED_WF_TYPE]
        @scoper = Workspace.current.all_workflows.public_send(workflow_type_scoper).send(workflows_type).latest
        reorder_hash = get_reorder_hash @scoper
        request_params[:reorderlist] = reorder_hash.to_json
        initial_position = get_reorder_hash @scoper
        reordered_items = @scoper.ids
        request_params[:initialItemsPosition] = initial_position.to_json
        request_params[:reorderedItems] = Array(reordered_items).map(&:to_s).join(',')
        request_params[:workspace_id] ||= Workspace.current.display_id
        fmt = @format || :html
        put :reorder_list, params: request_params, format: fmt
        @scoper.reload.each { |obj| obj.position.should be_eql reorder_hash[obj.id] }
      end
      it 'should render reorder_form' do
        module_id = { 'ticket' => 1, 'problem' => 2, 'change' => 3, 'release' => 4, 'config_item' => 5, 'task' => 6, 'application_user' => 8}[module_name]
        create_workflow({account_id: @account.id, module_id: module_id})
        test_active_wf = create_workflow({account_id: @account.id, module_id: module_id})
        test_active_wf.status = Workflow::STATES[:active]
        test_active_wf.save
        response = get :reorder, format: :html, params: { workspace_id: Workspace.current.display_id }
        expect(response.status).to be(200)
        workflows = controller.instance_variable_get('@workflows')
        expect(workflows.all? { |wf| wf.status == Workflow::STATES[:active] }).to be(true)
        expect(workflows.any? { |wf| wf.id == test_active_wf.id }).to be(true)
      end
    end
  end
  if(ticket_workflow)
    describe '#Parser Node' do
      context 'Workflow configuration - JSON Parser Node Configuration' do
        it 'should create a Parser Node after Event node, Node Flow: [Event<->Parser]' do
          # creating first node - event

          put :event, format: :json, params: { id: @workflow_parser.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_parser.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - parser
          @workflow_parser.reload
          put :node, format: :json, params: { label: 'test', wf_node: 50001, c: 2, r: 1, token: @workflow_parser.updated_at.to_i,
                       data:{source: { helpdesk_ticket:{ subject: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json,
                             title: 'test', label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_parser.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_parser.reload
          @workflow_parser.events.first.flow.should be_eql({1 => 50001})
        end

        it 'should create a Parser Node after Event node, Node Flow: [Event<->Parser<->Parser]' do
          # creating third node - parser

          put :event, format: :json, params: { id: @workflow_parser.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_parser.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - parser
          @workflow_parser.reload
          put :node, format: :json, params: { label: 'test', wf_node: 50001, c: 2, r: 1, token: @workflow_parser.updated_at.to_i,
                       data:{source: { helpdesk_ticket:{ subject: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json,
                             title: 'test', label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_parser.id}
          @workflow_parser.reload
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :node, format: :json, params: { label: 'test-1', wf_node: 50002, c: 3, r: 1, token: @workflow_parser.updated_at.to_i,
                       data:{source: { helpdesk_ticket:{ subject: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json,
                             title: 'test', label_id: 2}.to_json,
                       stage_id: 1, prev_node: {id: 50001}, prev_stage_id: 'NaN', id: @workflow_parser.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_parser.reload
          @workflow_parser.events.first.flow.should be_eql({1 => 50001, 50001 => 50002})
          @workflow_parser.events.first.nodes.find_by(wf_node: 50002).should_not be_nil
        end

        it 'should create a Action Node before Parser node, Node Flow: [Event<->Action<->Parser]' do
          # creating third node - action

          put :event, format: :json, params: { id: @workflow_parser.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_parser.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @workflow_parser.reload
          put :node, format: :json, params: { label: 'test', wf_node: 50001, c: 2, r: 1, token: @workflow_parser.updated_at.to_i,
                       data:{source: { helpdesk_ticket:{ subject: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json,
                             title: 'test', label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_parser.id}
          @workflow_parser.reload
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:3, r:1, token: @workflow_parser.updated_at.to_i,
                       data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_parser.id, stage_id: 1, prev_node:{id:1}, next_node: {id: 50001}}
          JSON.parse(response.body)['status'].should be true
          @workflow_parser.reload
          @workflow_parser.events.first.flow.should be_eql({1 => 40001, 40001 => 50001})
          @workflow_parser.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
        end

        it 'should create a Parser Node after Action node, Node Flow: [Event<->Parser<->Action<->Parser]' do
          # creating third node - action

          put :event, format: :json, params: { id: @workflow_parser.id, wf_node: 1, label: 'First event', c: 1, r: 1,
              token: @workflow_parser.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @workflow_parser.reload
          put :node, format: :json, params: { label: 'test', wf_node: 50001, c: 2, r: 1, token: @workflow_parser.updated_at.to_i,
                       data:{source: { helpdesk_ticket:{ subject: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json,
                             title: 'test', label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_parser.id}
          @workflow_parser.reload
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:3, r:1, token: @workflow_parser.updated_at.to_i,
                       data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_parser.id, stage_id: 1, prev_node:{id:50001}}
          @workflow_parser.reload
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :node, format: :json, params: { label: 'test-1', wf_node: 50002, c: 3, r: 1, token: @workflow_parser.updated_at.to_i,
                       data:{source: { helpdesk_ticket:{ subject: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json,
                             title: 'test', label_id: 2}.to_json,
                       stage_id: 1, prev_node: {id: 40001}, prev_stage_id: 'NaN', id: @workflow_parser.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_parser.reload
          @workflow_parser.events.first.flow.should be_eql({1 => 50001, 50001 => 40001, 40001 => 50002})
          @workflow_parser.events.first.nodes.find_by(wf_node: 50002).should_not be_nil
        end

        it 'should delete Parser Node, Node Flow: [Event<->Parser<->Action]' do

          put :event, format: :json, params: { id: @workflow_parser.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_parser.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - parser
          @workflow_parser.reload
          put :node, format: :json, params: { label: 'test', wf_node: 50001, c: 2, r: 1, token: @workflow_parser.updated_at.to_i,
                       data:{source: { helpdesk_ticket:{ subject: Faker::Lorem.sentence(word_count: 1), description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number}}.to_json,
                             title: 'test', label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_parser.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_parser.reload
          put :delete_node, format: :json, params: { id: @workflow_parser.id, token: @workflow_parser.updated_at.to_i, wf_node: 50001, stage_id: 1, prev_node:{id: 1}}
          JSON.parse(response.body)['status'].should be true
          @workflow_parser.reload
          @workflow_parser.events.first.nodes.find_by(wf_node: 50001).should be_nil
        end

      end
    end

    describe '#Webrequest Node' do
      context 'Workflow configuration - Webrequest Node Configuration' do
        it 'should create a Webrequest Node after Event node, Node Flow: [Event->Webrequest]' do

          put :event, format: :json, params: { id: @webreq_workflow.id, wf_node: 1, label: Faker::Lorem.sentence, c: 1, r: 1,
                        token: @webreq_workflow.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @webreq_workflow.reload
          put :node, format: :json, params: { label: Faker::Lorem.sentence, wf_node: 55001, c: 2, r: 1, token: @webreq_workflow.updated_at.to_i,
                       data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 2, username: Faker::Internet.email, password: Faker::Internet.password}.to_json, title: Faker::Lorem.sentence, label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @webreq_workflow.id}
          JSON.parse(response.body)['status'].should be true
          @webreq_workflow.reload
          @webreq_workflow.events.first.flow.should be_eql({1 => 55001})
          @webreq_workflow.events.first.nodes.find_by(wf_node: 55001).should_not be_nil
        end

        it 'should create a webrequest node next to another webrequest node - [Event->Webrequest->Webrequest]' do
          put :event, format: :json, params: { id: @webreq_workflow.id, wf_node: 1, label: Faker::Lorem.sentence, c: 1, r: 1,
                        token: @webreq_workflow.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @webreq_workflow.reload
          put :node, format: :json, params: { label: Faker::Lorem.sentence, wf_node: 55001, c: 2, r: 1, token: @webreq_workflow.updated_at.to_i,
                       data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 2, username: Faker::Internet.email, password: Faker::Internet.password}.to_json, title: Faker::Lorem.sentence, label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @webreq_workflow.id}
          @webreq_workflow.reload
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :create_special_node, format: :json, params: { id: @webreq_workflow.id, token: @webreq_workflow.updated_at.to_i, label: Faker::Lorem.sentence, wf_node: 55002,
                                        data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 3 }.to_json, title: Faker::Lorem.sentence, label_id: 2}.to_json,
                                        stage_id: 1, prev_node: {id: '55001'}, c: 3, r: 1, type: 'webrequest',
                                        hidden_stage: {wf_node: 2, label: 'Web Request Response', flow: 'prev', cond: 1, node_type: 'webrequest',
                                        data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 3 }.to_json, title: Faker::Lorem.sentence, label_id: 2}.to_json}}
          JSON.parse(response.body)['status'].should be true
          @webreq_workflow.reload
          @webreq_workflow.events.find_by(wf_node: 1).flow.should be_eql({1 => 55001, 55001 => 2 })
          @webreq_workflow.events.find_by(wf_node: 2).flow.should be_eql({2 => 55002})
        end

        it 'should create a special webrequest node - [Event->Webrequest->Webrequest->Action]' do
          put :event, format: :json, params: { id: @webreq_workflow.id, wf_node: 1, label: Faker::Lorem.sentence, c: 1, r: 1,
                        token: @webreq_workflow.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @webreq_workflow.reload
          put :node, format: :json, params: { stage_id: 1, prev_node:{id:1}, label: Faker::Lorem.sentence, wf_node: 55001, c: 2, r: 1, token: @webreq_workflow.updated_at.to_i,
                       data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 2, username: Faker::Internet.email, password: Faker::Internet.password}.to_json, title: Faker::Lorem.sentence, label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @webreq_workflow.id}
          @webreq_workflow.reload
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :create_special_node, format: :json, params: { id: @webreq_workflow.id, token: @webreq_workflow.updated_at.to_i, label: Faker::Lorem.sentence, wf_node: 55002,
                                        data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 3 }.to_json, title: Faker::Lorem.sentence, label_id: 2}.to_json,
                                        stage_id: 1, prev_node: {id: '55001'}, c: 3, r: 1, type: 'webrequest',
                                        hidden_stage: {wf_node: 2, label: 'Web Request Response', flow: 'prev', cond: 1, node_type: 'webrequest',
                                        data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 3 }.to_json, title: Faker::Lorem.sentence, label_id: 2}.to_json}}
          JSON.parse(response.body)['status'].should be true
          @webreq_workflow.reload
          @webreq_workflow.events.find_by(wf_node: 1).flow.should be_eql({1 => 55001, 55001 => 2 })
          @webreq_workflow.events.find_by(wf_node: 2).flow.should be_eql({2 => 55002})
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :create_special_node, format: :json, params: { id: @webreq_workflow.id, token: @webreq_workflow.updated_at.to_i, label: Faker::Lorem.sentence, wf_node: 40001,
                            data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}.to_json,
                            stage_id: 1, prev_node: {id: '55002'}, c: 4, r: 1, type: 'webrequest',
                            hidden_stage: {wf_node: 3, label: 'Web Request Response', flow: 'prev', cond: 1, node_type: 'webrequest',
                                           data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}.to_json}}
          JSON.parse(response.body)['status'].should be true
          @webreq_workflow.events.find_by(wf_node: 1).flow.should be_eql({1 => 55001, 55001 => 2, 55002 => 3})
          @webreq_workflow.events.find_by(wf_node: 2).flow.should be_eql({2 => 55002})
          @webreq_workflow.events.find_by(wf_node: 3).flow.should be_eql({3 => 40001})
        end

        it 'should not create webrequest v1 - url for users who dont use v1 [Event->Webrequest->Webrequest]' do
          allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(true)
          allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
          put :event, format: :json, params: { id: @webreq_workflow.id, wf_node: 1, label: Faker::Lorem.sentence, c: 1, r: 1,
                                               token: @webreq_workflow.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @webreq_workflow.reload
          put :node, format: :json, params: { label: Faker::Lorem.sentence, wf_node: 55001, c: 2, r: 1, token: @webreq_workflow.updated_at.to_i,
                                              data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 2, username: Faker::Internet.email, password: Faker::Internet.password}.to_json, title: Faker::Lorem.sentence, label_id: 1}.to_json,
                                              stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @webreq_workflow.id}
          @webreq_workflow.reload
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :create_special_node, format: :json, params: { id: @webreq_workflow.id, token: @webreq_workflow.updated_at.to_i, label: Faker::Lorem.sentence, wf_node: 55002,
                                                             data:{ request_type: 1, url: :"fs.com/itil/problems", title: Faker::Lorem.sentence, label_id: 2}.to_json,
                                                             stage_id: 1, prev_node: {id: '55001'}, c: 3, r: 1, type: 'webrequest',
                                                             hidden_stage: {wf_node: 2, label: 'Web Request Response', flow: 'prev', cond: 1, node_type: 'webrequest',
                                                                            data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 3 }.to_json, title: Faker::Lorem.sentence, label_id: 2}.to_json}}
          expect(JSON.parse(response.body)['status']).to be_eql(false)
        end

        it 'should create webrequest v1 - url for users who use v1 [Event->Webrequest->Webrequest]' do
          allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
          allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
          put :event, format: :json, params: { id: @webreq_workflow.id, wf_node: 1, label: Faker::Lorem.sentence, c: 1, r: 1,
                                               token: @webreq_workflow.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @webreq_workflow.reload
          put :node, format: :json, params: { label: Faker::Lorem.sentence, wf_node: 55001, c: 2, r: 1, token: @webreq_workflow.updated_at.to_i,
                                              data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 2, username: Faker::Internet.email, password: Faker::Internet.password}.to_json, title: Faker::Lorem.sentence, label_id: 1}.to_json,
                                              stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @webreq_workflow.id}
          @webreq_workflow.reload
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          put :create_special_node, format: :json, params: { id: @webreq_workflow.id, token: @webreq_workflow.updated_at.to_i, label: Faker::Lorem.sentence, wf_node: 55002,
                                                             data:{ request_type: 1, url: :"fs.com/itil/problems", title: Faker::Lorem.sentence, label_id: 2}.to_json,
                                                             stage_id: 1, prev_node: {id: '55001'}, c: 3, r: 1, type: 'webrequest',
                                                             hidden_stage: {wf_node: 2, label: 'Web Request Response', flow: 'prev', cond: 1, node_type: 'webrequest',
                                                                            data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 3 }.to_json, title: Faker::Lorem.sentence, label_id: 2}.to_json}}
          expect(JSON.parse(response.body)['status']).to be_eql(true)
          @webreq_workflow.reload
          expect(@webreq_workflow.events.find_by(wf_node: 1).flow).to be_eql({1 => 55001, 55001 => 2 })
          expect(@webreq_workflow.events.find_by(wf_node: 2).flow).to be_eql({2 => 55002})
        end

        it 'should delete a special webrequest v1 - url for users who use v1 node' do
          allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
          allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
          put :event, format: :json, params: { id: @webreq_workflow.id, wf_node: 1, label: Faker::Lorem.sentence, c: 1, r: 1,
                                               token: @webreq_workflow.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @webreq_workflow.reload
          put :node, format: :json, params: { label: Faker::Lorem.sentence, wf_node: 55001, c: 2, r: 1, token: @webreq_workflow.updated_at.to_i,
                                              data:{ request_type: 1, url: "fs.com/itil/problems", authentication: { auth_type: 2, username: Faker::Internet.email, password: Faker::Internet.password}.to_json, title: Faker::Lorem.sentence, label_id: 1}.to_json,
                                              stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @webreq_workflow.id}
          @webreq_workflow.reload
          put :delete_special_node, format: :json, params: { id: @webreq_workflow.id,
                                                             token: @webreq_workflow.updated_at.to_i, wf_node: 55001, stage_id: 1, prev_node: {id: 1}, hidden_stage: { wf_node: 1, flow: 'next'}}
          expect(JSON.parse(response.body)['status']).to be_eql(true)
          expect(@webreq_workflow.events.find_by(wf_node: 2)).to be_nil
        end

        it 'should not delete a special webrequest node' do
          @webreq_workflow.reload
          put :delete_special_node, format: :json, params: { id: @webreq_workflow.id,
                                      token: @webreq_workflow.updated_at.to_i, wf_node: 55001, stage_id: 1, m_nodes: {'40001' => {'c' => '2', 'r' => '1'}},
                                      prev_node: {id: 1}}
          JSON.parse(response.body)['status'].should be false
        end

        it 'should delete a special webrequest node[Event->Action]' do
          put :event, format: :json, params: { id: @webreq_workflow.id, wf_node: 1, label: Faker::Lorem.sentence, c: 1, r: 1,
                        token: @webreq_workflow.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @webreq_workflow.reload
          put :node, format: :json, params: { label: Faker::Lorem.sentence, wf_node: 55001, c: 2, r: 1, token: @webreq_workflow.updated_at.to_i,
                       data:{ request_type: 1, url: Faker::Internet.url, authentication: { auth_type: 2, username: Faker::Internet.email, password: Faker::Internet.password}.to_json, title: Faker::Lorem.sentence, label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @webreq_workflow.id}
          @webreq_workflow.reload
          put :delete_special_node, format: :json, params: { id: @webreq_workflow.id,
                                      token: @webreq_workflow.updated_at.to_i, wf_node: 55001, stage_id: 1, prev_node: {id: 1}, hidden_stage: { wf_node: 1, flow: 'next'}}
          JSON.parse(response.body)['status'].should be true
          @webreq_workflow.events.find_by(wf_node: 2).should be_nil
        end
      end
    end

    describe '#Expression Node' do
      context 'Workflow configuration - Expression Node Configuration' do
        it 'should create a Expression Node after Event node, Node Flow: [Event<->Expression]' do
          # creating first node - event

          put :event, format: :json, params: { id: @workflow_expression.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_expression.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - expression
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test', wf_node: 65001, c: 2, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.reload
          @workflow_expression.events.first.flow.should be_eql({1 => 65001})
          @workflow_expression.events.first.nodes.find_by(wf_node: 65001).should_not be_nil
        end

        it 'should create a Expression Node after Event node, Node Flow: [Event<->Expression<->Expression]' do
          # creating third node - parser

          put :event, format: :json, params: { id: @workflow_expression.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_expression.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - expression
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test', wf_node: 65001, c: 2, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 65002, c: 3, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 2}.to_json,
                       stage_id: 1, prev_node: {id: 65001}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.events.first.flow.should be_eql({1 => 65001, 65001 => 65002})
          @workflow_expression.events.first.nodes.find_by(wf_node: 65002).should_not be_nil
        end

        it 'should delete the Expression Node, Node Flow: [Event<->Expression]' do
          # deleting third node - expression
          @workflow_expression.reload
          put :event, format: :json, params: { id: @workflow_expression.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_expression.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - expression
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test', wf_node: 65001, c: 2, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 65002, c: 3, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 2}.to_json,
                       stage_id: 1, prev_node: {id: 65001}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.reload
          put :delete_node, format: :json, params: { id: @workflow_expression.id, token: @workflow_expression.updated_at.to_i, wf_node: 65002, stage_id: 1, prev_node:{id: 65001}}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.events.first.nodes.find_by(wf_node: 65002).should be_nil
        end

        it 'should create a Action Node after Expression node, Node Flow: [Event<->Expression<->Action]' do
          # creating third node - action

          put :event, format: :json, params: { id: @workflow_expression.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_expression.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - expression
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test', wf_node: 65001, c: 2, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          controller.instance_variable_set(:@event, nil)
          controller.instance_variable_set(:@node, nil)
          @workflow_expression.reload
          updated_at = @workflow_expression.updated_at
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:3, r:1, token: updated_at.to_i,
                       data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_expression.id, stage_id: 1, prev_node:{id:65001}}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.reload
          @workflow_expression.events.first.flow.should be_eql({1 => 65001, 65001 => 40001})
          @workflow_expression.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
        end

        it 'should create a Expression Node after Action node, Node Flow: [Event<->Expression<->Action<->Expression]' do

          put :event, format: :json, params: { id: @workflow_expression.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_expression.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - expression
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test', wf_node: 65001, c: 2, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:3, r:1, token: @workflow_expression.updated_at.to_i,
                       data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_expression.id, stage_id: 1, prev_node:{id:65001}}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 65002, c: 3, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 2}.to_json,
                       stage_id: 1, prev_node: {id: 40001}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.reload
          @workflow_expression.events.first.flow.should be_eql({1 => 65001, 65001 => 40001, 40001 => 65002})
          @workflow_expression.events.first.nodes.find_by(wf_node: 65002).should_not be_nil
        end

        it 'should delete Expression Node, Node Flow: [Event<->Expression<->Action]' do
          put :event, format: :json, params: { id: @workflow_expression.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_expression.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - expression
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test', wf_node: 65001, c: 2, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:3, r:1, token: @workflow_expression.updated_at.to_i,
                       data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_expression.id, stage_id: 1, prev_node:{id:65001}}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          controller.instance_variable_set(:@event, nil)
          controller.instance_variable_set(:@node, nil)
          @workflow_expression.reload
          updated_at = @workflow_expression.updated_at
          put :node, format: :json, params: { label: 'test-1', wf_node: 65002, c: 3, r: 1, token: updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 2}.to_json,
                       stage_id: 1, prev_node: {id: 40001}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.reload
          put :delete_node, format: :json, params: { id: @workflow_expression.id, token: @workflow_expression.updated_at.to_i, wf_node: 65002, stage_id: 1, prev_node:{id: 40001}}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.events.first.nodes.find_by(wf_node: 65002).should be_nil
        end

        it 'should create a condition Node after Expression node, Node Flow: [Event<->Expression<->condition]' do

          put :event, format: :json, params: { id: @workflow_expression.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_expression.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - expression
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test', wf_node: 65001, c: 2, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          @workflow_expression.reload
          put :node, format: :json, params: { id: @workflow_expression.id, token: @workflow_expression.updated_at.to_i, label: 'condition', wf_node: 20001, stage_id: 1, prev_node: {id: 65001},
                       data: {'any' => [{'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}]}.to_json, c: 3, r: 1}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.events.first.flow.should be_eql({1 => 65001, 65001 => 20001})
        end

        it 'should create a Action Node after Expression condition node, Node Flow: [Event<->Expression<->condition<->action]' do
          # creating action after condition

          put :event, format: :json, params: { id: @workflow_expression.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_expression.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - expression
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'test', wf_node: 65001, c: 2, r: 1, token: @workflow_expression.updated_at.to_i,
                       data: {output_type: '2', exp_body: '2+3' , label_id: 1}.to_json,
                       stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_expression.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          @workflow_expression.reload
          put :node, format: :json, params: { id: @workflow_expression.id, token: @workflow_expression.updated_at.to_i, label: 'condition', wf_node: 20001, stage_id: 1, prev_node: {id: 65001},
                       data: {'any' => [{'name' => "#{module_name}_type", 'operator' => 'is', 'value' => 'Service Request'}]}.to_json, c: 3, r: 1}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          @workflow_expression.reload
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:4, r:1, token: @workflow_expression.updated_at.to_i,
                       data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_expression.id, stage_id: 1, prev_node:{id:20001, condition: 1}}
          JSON.parse(response.body)['status'].should be true
          @workflow_expression.reload
          @workflow_expression.events.first.flow.should be_eql({1 => 65001, 65001 => 20001, 20001 => {1 => 40001}})
          @workflow_expression.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
        end
      end
    end

    describe '#Timer Node' do
      context 'Workflow configuration - Timer Node Configuration' do
        it 'should create a Timer Node' do
          # creating first node - event

          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - timer
          @workflow_timer.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_timer.reload
          @workflow_timer.events.first.flow.should be_eql({1 => 80001})
          @workflow_timer.events.first.nodes.find_by(wf_node: 80001).should_not be_nil
        end

        it 'should create a Action Node after Timer node, Node Flow: [Event<->Timer<->Action]' do
          # creating third node - action

          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - timer
          @workflow_timer.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          controller.instance_variable_set(:@event, nil)
          controller.instance_variable_set(:@node, nil)
          @workflow_timer.reload
          updated_at = @workflow_timer.updated_at
          allow_any_instance_of(Workflow::WfBase).to receive(:updated_at).and_return(updated_at)
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:4, r:1, token: updated_at.to_i,
                      data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_timer.id, stage_id: 1, prev_node:{id: 80001}}
          JSON.parse(response.body)['status'].should be true
          @workflow_timer.reload
          @workflow_timer.events.first.flow.should be_eql({1 => 80001, 80001 => 40001})
          @workflow_timer.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
        end

        it 'should not create a Timer Node - with invalid configuration' do

          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - timer
          @workflow_timer.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          controller.instance_variable_set(:@event, nil)
          controller.instance_variable_set(:@node, nil)
          @workflow_timer.reload
          updated_at = @workflow_timer.updated_at
          allow_any_instance_of(Workflow::WfBase).to receive(:updated_at).and_return(updated_at)
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:4, r:1, token: updated_at.to_i,
                      data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_timer.id, stage_id: 1, prev_node:{id: 80001}}
          JSON.parse(response.body)['status'].should be true
          @workflow_timer.reload
          @workflow_timer.events.first.flow.should be_eql({1 => 80001, 80001 => 40001})
          @workflow_timer.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          controller.instance_variable_set(:@event, nil)
          controller.instance_variable_set(:@node, nil)
          @workflow_timer.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 80002, c: 5, r: 1, token: updated_at.to_i,
            data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
            time: {value: 0, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 40001}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          JSON.parse(response.body)['status'].should be false
          @workflow_timer.reload
          @workflow_timer.events.first.flow.should be_eql({1 => 80001, 80001 => 40001})
          @workflow_timer.events.first.nodes.find_by(wf_node: 80002).should be_nil
        end

        it 'should create a Timer Node - with valid configuration' do
          # creating third node - timer

          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          # creating second node - timer
          @workflow_timer.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          JSON.parse(response.body)['status'].should be true
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          controller.instance_variable_set(:@event, nil)
          controller.instance_variable_set(:@node, nil)
          @workflow_timer.reload
          updated_at = @workflow_timer.updated_at
          allow_any_instance_of(Workflow::WfBase).to receive(:updated_at).and_return(updated_at)
          put :node, format: :json, params: { label: 'Set priority as low', wf_node: 40001, c:4, r:1, token: updated_at.to_i,
                      data:{target: :ticket, actions:[{name: 'priority', value: 1}]}.to_json, id: @workflow_timer.id, stage_id: 1, prev_node:{id: 80001}}
          JSON.parse(response.body)['status'].should be true
          @workflow_timer.reload
          @workflow_timer.events.first.flow.should be_eql({1 => 80001, 80001 => 40001})
          @workflow_timer.events.first.nodes.find_by(wf_node: 40001).should_not be_nil
          controller.instance_variable_set(:@prev_node, nil)
          controller.instance_variable_set(:@next_node, nil)
          controller.instance_variable_set(:@event, nil)
          controller.instance_variable_set(:@node, nil)
          @workflow_timer.reload
          put :node, format: :json, params: { label: 'test-2', wf_node: 80003, c: 3, r: 1, token: updated_at.to_i,
                       data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                       time: {value: 70, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                       stage_id: 1, prev_node: {id: 40001}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          JSON.parse(response.body)['status'].should be true
          @workflow_timer.reload
          @workflow_timer.events.first.flow.should be_eql({1 => 80001, 80001 => 40001, 40001 => 80003})
          @workflow_timer.events.first.nodes.find_by(wf_node: 80003).should_not be_nil
        end

        it 'should create a Timer Node when total timer node count is less than limit - without limit feature' do
          allow_any_instance_of(Workflow::WorkflowNode.const_get(:ActiveRecord_AssociationRelation)).to receive(:count).and_return(1)
          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @workflow_timer.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          @workflow_timer.reload
          JSON.parse(response.body)['status'].should be true
        end

        it 'should create a Timer Node when timer node limit is not reached per branch - with limit feature' do
          allow_any_instance_of(Workflow::WorkflowNode.const_get(:ActiveRecord_AssociationRelation)).to receive(:count).and_return(6)
          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @workflow_timer.reload
          event = @workflow_timer.main_event
          event.flow = { 1 => 80001 }
          event.save
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          @workflow_timer.reload
          JSON.parse(response.body)['status'].should be false
        end

        it 'should create a Timer Node when timer node limit is not reached per branch invalid config - with limit feature' do
          allow_any_instance_of(Workflow::WorkflowNode.const_get(:ActiveRecord_AssociationRelation)).to receive(:count).and_return(6)
          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @workflow_timer.reload
          event = @workflow_timer.main_event
          event.flow = { 1 => 80001 }
          event.save
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, next_node: {id: 80002}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          @workflow_timer.reload
          JSON.parse(response.body)['status'].should be false
        end

        it 'should create a Timer Node total timer node count is less than limit - with limit feature' do
          allow_any_instance_of(Workflow::WorkflowNode.const_get(:ActiveRecord_AssociationRelation)).to receive(:count).and_return(1)
          flow = { 1 => 8000 }
          allow_any_instance_of(Workflow::WorkflowEvent.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:flow).and_return(flow)
          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @workflow_timer.reload
          event = @workflow_timer.main_event
          event.flow = { 1 => 80001 }
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          JSON.parse(response.body)['status'].should be true
        end

        it 'should skip timer limit check for update' do
          allow_any_instance_of(Workflow::WorkflowNode.const_get(:ActiveRecord_AssociationRelation)).to receive(:count).and_return(1)
          put :event, format: :json, params: { id: @workflow_timer.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                        token: @workflow_timer.updated_at.to_i, data: {events: [{name: "#{module_name}_type", operator: 'is', value: 'Service Request'}]}.to_json}
          @workflow_timer.reload
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          @workflow_timer.reload
          JSON.parse(response.body)['status'].should be true
          put :node, format: :json, params: { label: 'test-1', wf_node: 80001, c: 2, r: 1, token: @workflow_timer.updated_at.to_i,
                      data: { based_on: {value: '1'}, title: 'secs', evaluate_on: 'ticket', name: 'time_node',
                        time: {value: 60, format: '1'}, label_id: '1'}.to_json, type: 'timer',
                      stage_id: 1, prev_node: {id: 1}, prev_stage_id: 'NaN', id: @workflow_timer.id}
          @workflow_timer.reload
          JSON.parse(response.body)['status'].should be true
        end

      end
    end
  end

  if(ticket_workflow)
    describe '#Associated asset added' do
      it 'when added as event' do
        @wf_associated_asset.reload
        put :event, format: :json, params: { id: @wf_associated_asset.id, wf_node: 1, label: 'Associated asset is added', c: 1, r: 1,
                      token: @wf_associated_asset.updated_at.to_i, data: {events: [{name: 'associated_asset_added'}]}.to_json}
        @wf_associated_asset.reload
        @wf_associated_asset.events.first.wf_node.should be_eql(1)
        @wf_associated_asset.events.first.label.should be_eql('Associated asset is added')
        @wf_associated_asset.events.first.data[:events][0][:name].should be_eql('associated_asset_added')
      end
    end
  end

  describe '#save_onboarding_progress' do
    before(:each) do
      Config.destroy_nuo_progress!
      Config.clear_cache_for(:nuo_progress)
    end

    context 'when can_save_progress? returns false' do
      it 'should not save onboarding guide progress with workflow create' do
        allow(controller).to receive(:can_save_progress?).and_return(false)
        workflow_name = "created by #{Faker::Name.name}"
        post :create , format: :json, params: { name: workflow_name, description: Faker::Lorem.sentence(word_count: 3), workspace_id: Workspace.current.display_id }
        @account.all_workflows.send(workflows_type).find_by(name: workflow_name).should_not be_nil
        expect(Config.nuo_progress).to be_nil
      end
    end
    context 'when can_save_progress? returns true' do
      it 'should save onboarding guide progress with workflow create' do
        allow(controller).to receive(:can_save_progress?).and_return(true)
        workflow_name = "created by #{Faker::Name.name}"
        post :create , format: :json, params: { name: workflow_name, description: Faker::Lorem.sentence(word_count: 3), workspace_id: Workspace.current.display_id }
        @account.all_workflows.send(workflows_type).find_by(name: workflow_name).should_not be_nil
        expect(Config.nuo_progress[:config]['recommended_features']['helpdesk_management']).to include({'automate_ticket_resolution' => true})
      end
    end
  end

  if(itam_reader_node)
    describe '#node_data for itam reader nodes' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it 'should return nodes_data for the reader with inventory asset fields' do
        workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       reader_hash(60001, :all, 'inventory_asset_fields', 'inventory asset fields', 'id', 'is', 5465, 'inventory_assets', '1'),
                       action_hash(40001, module_name.to_s, 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
            }]
          }
        wf = create_consolidated_workflow(workflow_hash)
        stub_fields_response('asset', stubbed_asset_fields_from_itam)

        get :nodes_data, format: :json, params: { id: wf.id }
        assert_response 200
        JSON.parse(response.body)
        ensure
          wf&.destroy
      end

      it 'should return nodes_data for the reader with inventory device fields' do
        workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name.to_sym], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       reader_hash(60001, :all, 'inventory_device_fields', 'inventory device fields', 'id', 'is', 5465, 'inventory_devices', '1'),
                       action_hash(40001, module_name.to_s, 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
            }]
          }
        wf = create_consolidated_workflow(workflow_hash)
        stub_fields_response('device', stubbed_device_fields_from_itam)

        get :nodes_data, format: :json, params: { id: wf.id }
        assert_response 200
        JSON.parse(response.body)
        ensure
          wf&.destroy
      end

      it 'should return nodes_data for the reader with inventory resource fields' do
        workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name.to_sym], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       reader_hash(60001, :all, 'inventory_resource_fields', 'inventory resource fields', 'id', 'is', 5465, 'inventory_resources', '1'),
                       action_hash(40001, module_name.to_s, 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
            }]
          }
        wf = create_consolidated_workflow(workflow_hash)
        stub_fields_response('resource', stubbed_resource_fields_from_itam)

        get :nodes_data, format: :json, params: { id: wf.id }
        assert_response 200
        JSON.parse(response.body)
        ensure
          wf&.destroy
      end

    end

    describe '#node_info for reader node with itam fields' do

      context  'when itam_powered_from_device42 flag is disabled' do

        before(:each) do
         allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
       end

        it 'should not fetch itam field type meta values' do
         workflow_hash = {
           name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
           status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name.to_sym], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
           events: [{
                    wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                    nodes: [
                      reader_hash(60001, :all, 'inventory_asset_fields', 'inventory asset fields', 'asset_type_id', 'is', '1', 'inventory_assets', 'read from assets', nil, 'asset_types'),
                      action_hash(40001, module_name.to_s, 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                    ]
           }]
         }
         wf = create_consolidated_workflow(workflow_hash)
         expect_any_instance_of(described_class).not_to receive(:add_itam_meta_values)

         get :node_info, format: :json, params: { id: wf.id, wf_node: 60001, stage_id: 1 }

         assert_response 200
         response_data = JSON.parse(response.body)
         expect(response_data['item']['data']['meta_data']).not_to be_eql({ 'asset_type_id' => { '1' => 'Projector'}})
       ensure
         wf&.destroy
       end

      end

      context  'when itam_powered_from_device42 flag is enabled' do

        before(:each) do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        end

        it 'should return node_info with asset types meta values for inventory asset reader entity' do
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       reader_hash(60001, :all, 'inventory_asset_fields', 'inventory asset fields', 'asset_type_id', 'is', '1', 'inventory_assets', 'read from assets', nil, 'asset_types'),
                       action_hash(40001, module_name.to_s, 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)
          allow_any_instance_of(Itam::Services::Cmdb::AssetTypesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_asset_types({ 1 => 'Projector'}))

          get :node_info, format: :json, params: { id: wf.id, wf_node: 60001, stage_id: 1 }

          assert_response 200
          response_data = JSON.parse(response.body)
          expect(response_data['item']['data']['meta_data']).to be_eql({ 'asset_type_id' => { '1' => 'Projector'}})
        ensure
          wf&.destroy
        end

        it 'should return node_info with physical subtypes meta values for inventory device reader entity' do
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       reader_hash(60001, :all, 'inventory_device_fields', 'inventory device fields', 'physicalsubtype_id', 'is', '2', 'inventory_devices', 'read from devices', nil, 'physical_subtypes'),
                       action_hash(40001, module_name.to_s, 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)
          allow_any_instance_of(Itam::Services::Cmdb::PhysicalSubtypesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_physical_subtypes({ 2 => 'Rackable'}))

          get :node_info, format: :json, params: { id: wf.id, wf_node: 60001, stage_id: 1 }

          assert_response 200
          response_data = JSON.parse(response.body)
          expect(response_data['item']['data']['meta_data']).to be_eql({ 'physicalsubtype_id' => { '2' => 'Rackable'}})
        ensure
          wf&.destroy
        end

      end

    end

    describe 'validate reader node execution' do

      let(:test_group) { create_group(@account, workspace_id: Workspace.primary_workspace.display_id) }

      before(:each) do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        if module_name.eql?('ticket')
          allow_any_instance_of(Helpdesk::Ticket).to receive(:config_item_details).and_return(Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService::CI_CENTRAL_FIELDS.index_with { [] })
          allow_any_instance_of(Itam::Cmdb::Request).to receive(:ticket_impact_analysis?).and_return(false)
        end
        if module_name.eql?('change')
          allow_any_instance_of(Itil::Change).to receive(:config_item_details).and_return(Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService::CI_CENTRAL_FIELDS.index_with { [] })
          allow_any_instance_of(Itil::Change).to receive(:analyse_impacts?).and_return(false)
        end
        @test_record = safe_send("create_#{module_name}")
      end

      after(:each) do
        @test_record&.destroy
      end

      it 'should evaluate reader node for inventory assets entity' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 60001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: {1 => 60001, 60001 => 40001}, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     reader_hash(60001, :all, 'inventory_asset_fields', 'inventory asset fields', 'id', 'is', '1', 'inventory_assets', '1'),
                     action_hash(40001, module_name, Faker::Lorem.sentence(word_count: 1), 'group_id', 'group_id', nil, nil, 'reader', '60001' ) # set asset name to description
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)
        allow_any_instance_of(Va::ReaderNode).to receive(:context_data).and_return({})
        stub_reader_response('Itam::Services::Cmdb::AssetsReader', stubbed_inventory_assets_reader_response({name: 'test asset 1', group_id: test_group.id}))
        stub_fields_response('asset', stubbed_asset_fields_from_itam)

        Sidekiq::Testing.inline! do
          @test_record.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1] }})
        end

        expect(@test_record.reload.group_id).to be_eql(test_group.id)
      ensure
        wf&.destroy
      end

      it 'should evaluate reader node for inventory devices entity' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 60001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: {1 => 60001, 60001 => 40001}, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     reader_hash(60001, :all, 'inventory_device_fields', 'inventory device fields', 'id', 'is', '1', 'inventory_devices', '1'),
                     action_hash(40001, module_name, Faker::Lorem.sentence(word_count: 1), 'group_id', 'group_id', nil, nil, 'reader', '60001' ) # set asset name to description
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)
        allow_any_instance_of(Va::ReaderNode).to receive(:context_data).and_return({})
        stub_reader_response('Itam::Services::Cmdb::DevicesReader', stubbed_inventory_devices_reader_response({name: 'test device 1', group_id: test_group.id}))
        stub_fields_response('device', stubbed_device_fields_from_itam)

        Sidekiq::Testing.inline! do
          @test_record.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1] }})
        end

        expect(@test_record.reload.group_id).to be_eql(test_group.id)
      ensure
        wf&.destroy
      end

      it 'should evaluate reader node for inventory resources entity' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 60001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: {1 => 60001, 60001 => 40001}, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     reader_hash(60001, :all, 'inventory_resource_fields', 'inventory resource fields', 'id', 'is', '1', 'inventory_resources', '1'),
                     action_hash(40001, module_name, Faker::Lorem.sentence(word_count: 1), 'group_id', 'group_id', nil, nil, 'reader', '60001' ) # set asset name to description
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)
        allow_any_instance_of(Va::ReaderNode).to receive(:context_data).and_return({})
        stub_reader_response('Itam::Services::Cmdb::ResourcesReader', stubbed_inventory_resources_reader_response({name: 'test resource 1', group_id: test_group.id}))
        stub_fields_response('resource', stubbed_resource_fields_from_itam)

        Sidekiq::Testing.inline! do
          @test_record.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1] }})
        end

        expect(@test_record.reload.group_id).to be_eql(test_group.id)
      ensure
        wf&.destroy
      end

      it 'should evaluate reader node when no data is returned inventory resources entity' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 60001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: {1 => 60001, 60001 => 40001}, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     reader_hash(60001, :all, 'inventory_resource_fields', 'inventory resource fields', 'id', 'is', '1', 'inventory_resources', '1'),
                     action_hash(40001, module_name, Faker::Lorem.sentence(word_count: 1), 'group_id', 'group_id', nil, nil, 'reader', '60001' ) # set asset name to description
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)
        allow_any_instance_of(Va::ReaderNode).to receive(:context_data).and_return({})
        stub_reader_response('Itam::Services::Cmdb::ResourcesReader', { 'resource' => [] })
        stub_fields_response('resource', stubbed_resource_fields_from_itam)

        Sidekiq::Testing.inline! do
          @test_record.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1] }})
        end

        expect(@test_record.reload.group_id).to be_nil
      ensure
        wf&.destroy
      end

    end

  end

  if(associated_ci_condition)
    describe '#node_info for associated CIs condition' do

      context 'when itam_powered_from_device42 flag is disabled' do

        it 'should not fetch asset names from itam' do
          allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       filter_hash(20001, :any, module_name.to_s, 'associated_d42_business_service_ids', 'is_empty', nil, 'Associated Inventory BS is empty')
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)
          expect_any_instance_of(described_class).not_to receive(:add_itam_entity_names)
          expect_any_instance_of(described_class).to receive(:add_asset_names)

          get :node_info, format: :json, params: { id: wf.id, wf_node: 20001, stage_id: 1 }

          assert_response 200
        ensure
          wf&.destroy
        end

      end

      context 'when itam_powered_from_device42 flag is enabled' do

        before_all do
          Account.current.enable_itam_powered_from_device42!
        end

        it 'should not fetch CI names for non condition nodes' do
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       filter_hash(20001, :any, module_name.to_s, 'associated_d42_business_service_ids', 'is_empty', nil, 'Associated Inventory BS is empty'),
                       action_hash(40001, module_name.to_s, 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)

          get :node_info, format: :json, params: { id: wf.id, wf_node: 40001, stage_id: 1 }

          assert_response 200
          response_data = JSON.parse(response.body)
          expect(response_data['item']['data']['any']).to be_nil
          expect(response_data['item']['data']['all']).to be_nil
        ensure
          wf&.destroy
        end

        it 'should not fetch CI names associated ci entities are not present in condition' do
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       filter_hash(20001, :any, module_name.to_s, 'priority', 'is', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], 'high priority')
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)

          get :node_info, format: :json, params: { id: wf.id, wf_node: 20001, stage_id: 1 }

          assert_response 200
          response_data = JSON.parse(response.body)
          expect(response_data['item']['data']['any'][0].key?('ci_names')).to be_falsey
        ensure
          wf&.destroy
        end

        it 'should fetch CI names for includes operator with values' do
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       filter_hash(20001, :any, module_name.to_s, 'associated_d42_business_service_ids', 'includes_any', %w[1 2], 'Associated Inventory BS is includes')
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)
          allow_any_instance_of(Itam::Services::Cmdb::BusinessServicesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_business_services({ 1 => 'business_service1', 2 => 'business_service2'}))

          get :node_info, format: :json, params: { id: wf.id, wf_node: 20001, stage_id: 1 }

          assert_response 200
          response_data = JSON.parse(response.body)
          expect(response_data['item']['data']['any'][0]['ci_names']).to be_eql([ [1, 'business_service1'], [2, 'business_service2'] ])
        ensure
          wf&.destroy
        end

        it 'should fetch CI names for not_includes operator with values' do
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       filter_hash(20001, :all, module_name.to_s, 'associated_d42_asset_ids', 'not_includes', %w[1 2], 'Associated Inventory assets not includes')
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)
          allow_any_instance_of(Itam::Services::Cmdb::AssetsReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_assets({ 1 => 'asset1', 2 => 'asset2'}))

          get :node_info, format: :json, params: { id: wf.id, wf_node: 20001, stage_id: 1 }

          assert_response 200
          response_data = JSON.parse(response.body)
          expect(response_data['item']['data']['all'][0]['ci_names']).to be_eql([ [1, 'asset1'], [2, 'asset2'] ])
        ensure
          wf&.destroy
        end

        it 'should not fetch CI names is_empty operator' do
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       filter_hash(20001, :all, module_name.to_s, 'associated_d42_asset_ids', 'is_empty', nil, 'Associated Inventory assets is empty')
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)
          expect_any_instance_of(Itam::Services::Cmdb::AssetsReader).not_to receive(:filter_and_pluck)

          get :node_info, format: :json, params: { id: wf.id, wf_node: 20001, stage_id: 1 }

          assert_response 200
          response_data = JSON.parse(response.body)
          expect(response_data['item']['data']['all'][0]['ci_names']).to be_empty
        ensure
          wf&.destroy
        end

        it 'should not fetch CI names is_not_empty operator' do
          workflow_hash = {
            name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
            status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
            events: [{
                     wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                     nodes: [
                       filter_hash(20001, :all, module_name.to_s, 'associated_d42_resource_ids', 'is_not_empty', nil, 'Associated Inventory assets is empty')
                     ]
            }]
          }
          wf = create_consolidated_workflow(workflow_hash)
          expect_any_instance_of(Itam::Services::Cmdb::ResourcesReader).not_to receive(:filter_and_pluck)

          get :node_info, format: :json, params: { id: wf.id, wf_node: 20001, stage_id: 1 }

          assert_response 200
          response_data = JSON.parse(response.body)
          expect(response_data['item']['data']['all'][0]['ci_names']).to be_empty
        ensure
          wf&.destroy
        end

        if change_workflow

          it 'should fetch CI names for imapcted business service entity' do
            workflow_hash = {
              name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
              status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST[module_name], additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
              events: [{
                       wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                       nodes: [
                         filter_hash(20001, :any, module_name.to_s, 'impacted_d42_business_service_ids', 'includes_any', %w[1 2], 'Associated Inventory BS is includes')
                       ]
              }]
            }
            wf = create_consolidated_workflow(workflow_hash)
            allow_any_instance_of(Itam::Services::Cmdb::BusinessServicesReader).to receive(:filter_and_pluck).with(anything).and_return(filter_and_pluck_response_of_business_services({ 1 => 'business_service1', 2 => 'business_service2'}))

            get :node_info, format: :json, params: { id: wf.id, wf_node: 20001, stage_id: 1 }

            assert_response 200
            response_data = JSON.parse(response.body)
            expect(response_data['item']['data']['any'][0]['ci_names']).to be_eql([ [1, 'business_service1'], [2, 'business_service2'] ])
          ensure
            wf&.destroy
          end

        end

        after(:all) do
          Account.current.clear_itam_powered_from_device42!
        end

      end
    end
  end

  def slack_config_params(allow_slash_command, action = false)
    allow_dm = action ? '1' : true
    params = {
        'public_channels' => ['C2A105MPA'],
        'public_labels' => '#general',
        'private_channels' => ['G9L2GGLQ5'],
        'private_labels' => '#p1',
        'allow_dm' => allow_dm,
        'allow_slash_command' => allow_slash_command,
        'team_id' => 'T2A0X8M4L'
    }
    unless action
      params['oauth_token'] = SecureRandom.uuid
      params['bot_token'] = SecureRandom.uuid
    end
    params
  end

  def install_slack
    @slack_app = Account.current.installed_app_data(:slack)
    return if @slack_app != nil
    return unless @slack_app == nil
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @slack_app = FactoryBot.build(:installed_application,
                                   'application_id' => Integrations::Application.find_by(name: 'slack').id,
                                   'account_id' => @account.id,
                                   'configs' => { inputs: slack_config_params(true) }
    )
    @slack_app.save
  end
end
