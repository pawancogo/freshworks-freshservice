# frozen_string_literal: true
require 'spec_helper'
RSpec.shared_examples :BaseExecutor do |module_name:|
  include TicketHelper
  include WorkflowsHelper
  include Itil::BoLegoHelper
  include Workflow::FunctionalDataUtil
  include ScheduledWorkflowHelper

  module_id = Workflow::WF_MODULES_LIST[module_name]
  let(:module_name) { module_name }
  module_workflow_map = { 'ittask' => 'task', 'configitem' => 'asset', 'applicationuser' => 'application_user' }.freeze
  let(:target) { module_workflow_map.fetch(module_name) { module_name } }
  let(:error_inputs) { [nil, 1, '1'] }

  ENTITY_COUNT = 5

  def create_schedule_workflow(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_hash(workspace_id, module_id, module_name, entity_args)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_without_main_event(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_without_main_event_hash(workspace_id, module_id, module_name)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_with_reader(workspace_id, module_id)
    business_object, local_entity = create_test_bo
    allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
    allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
    workflow_hash = get_schedule_workflow_with_reader_hash(workspace_id, business_object.id, module_id, module_name)
    create_consolidated_workflow(workflow_hash)
  end

  context "Scheduled Workflow functional tests - module_id #{module_name}" do
    it 'method - wf_valid?' do
      executor_class = initialize_executor(module_id)
      workflow_without_main_event = create_schedule_workflow_without_main_event(Workspace.current.display_id, module_id)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      @performer = Account.current.system_user_from_cache
      allow(@performer).to receive(:blank?).and_return(false)
      # todo true case
      inputs = [[nil, false], [Workflow::WfBase.new, false], [workflow_without_main_event, false], [workflow, false]]
      inputs.each do |input, expected|
        expect(executor_class.new.send(:wf_valid?, input)).to eq(expected)
      end
    end
    it 'method - ws_valid?' do
      executor_class = initialize_executor(module_id)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      inputs = [[nil, false], [Workspace.current, true]]
      inputs.each do |input, expected|
        expect(executor_class.new.send(:ws_valid?, input, workflow)).to eq(expected)
      end
    end
    it 'method - collect_tag_names' do
      executor_class = initialize_executor(module_id)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      inputs = [workflow]
      inputs.each do |input|
        expect(executor_class.new.send(:collect_tag_names, input)).to be_a(Array)
      end
      error_inputs.each do |input|
        expect { executor_class.new.send(:collect_tag_names, input) }.to raise_error(NoMethodError)
      end
    end
    it 'method - process_tag_callbacks' do
      executor_class = initialize_executor(module_id)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      inputs = [workflow]
      inputs.each do |input|
        expect(executor_class.new.send(:process_tag_callbacks, input)).to be_a(Array)
      end
      error_inputs.each do |input|
        expect { executor_class.new.send(:process_tag_callbacks, input) }.to raise_error(NoMethodError)
      end
    end
    it 'method - execute_wf' do
      executor_class = initialize_executor(module_id)
      entity = create_entity(module_id, entity_args)
      inputs = [entity]
      inputs.each do |input|
        expect(executor_class.new.send(:execute_wf, input)).to be_truthy
      end
      error_inputs.each do |input|
        expect { executor_class.new.send(:execute_wf, input) }.to raise_error(NoMethodError)
      end
    end
    it 'method - perform' do
      executor_class = initialize_executor(module_id)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      inputs = [{ account_id: @account.id, workflow_id: workflow.id }]
      inputs.each do |input|
        expect(executor_class.new.send(:perform, input)).to be_a(Array)
      end
      error_inputs = [{ account_id: @account.id, workflow_id: nil }, { account_id: @account.id, workflow_id: 1 }]
      error_inputs.each do |input|
        expect(executor_class.new.send(:perform, input)).to eq(nil)
      end
    end
  end
end

# frozen_string_literal: true
require 'spec_helper'
RSpec.shared_examples :ScheduledWorkflowBehavioral do |module_name:|
  include TicketHelper
  include WorkflowsHelper
  include Itil::BoLegoHelper
  include Workflow::FunctionalDataUtil
  include ScheduledWorkflowHelper

  ENTITY_COUNT = 5
  module_id = Workflow::WF_MODULES_LIST[module_name]
  let(:module_name) { module_name }
  module_workflow_map = { 'ittask' => 'task', 'configitem' => 'asset', 'applicationuser' => 'application_user' }.freeze
  let(:target) { module_workflow_map.fetch(module_name) { module_name } }

  before(:each) do
    allow_any_instance_of(User).to receive(:system_user?).and_return(true)
    allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
    allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
    allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
    allow_any_instance_of(Itil::ServiceObjects::SlaService).to receive(:calculate_resolution_time_by_bhrs).and_return(1000)
  end

  def create_schedule_workflow(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_hash(workspace_id, module_id, target, entity_args)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_without_main_event(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_without_main_event_hash(workspace_id, module_id, target)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_with_reader(workspace_id, module_id)
    business_object, local_entity = create_test_bo
    allow(Lego::LegoEntity).to receive(:find).and_return(local_entity)
    allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
    workflow_hash = get_schedule_workflow_with_reader_hash(workspace_id, business_object.id, module_id, target, entity_args)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_multiple_filter(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_multiple_filter_hash(workspace_id, module_id, target, entity_args)
    create_consolidated_workflow(workflow_hash)
  end

  context "Scheduled Workflow Behavioral tests - module #{module_name}" do
    it 'Fields filter' do
      entity1 = create_entity(module_id, entity_args)
      entity2 = create_entity(module_id, entity_args.merge(created_at: 7.months.ago))
      entity3 = create_entity(module_id, entity_args)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      expect(entity1.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      expect(entity3.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      expect(entity2.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[(module_name == 'configitem') ? :high : :medium])
    end
    it 'Multiple Fields filter' do
      # priority and status filter
      entity1 = create_entity(module_id, entity_args.merge({ status: 2 }))
      entity2 = create_entity(module_id, entity_args.merge({ status: 3 }))
      workflow = create_schedule_workflow_multiple_filter(Workspace.current.display_id, module_id)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      expect(entity1.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      expect(entity2.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
    end
    it 'Invalid workspace' do
      entity1 = create_entity(module_id, entity_args)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      workflow.workspace_id = nil
      workflow.save!(validate: false)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      expect(entity1.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
    end
    it 'Invalid workflow' do
      entity1 = create_entity(module_id, entity_args)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      workflow.main_event.main_cond = nil
      workflow.save!(validate: false)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      expect(entity1.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
    end

    it 'Ticket already waiting for timer event' do
      entity1 = create_entity(module_id, entity_args)
      entity2 = create_entity(module_id, entity_args)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)
      expect(entity1.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      expect(entity2.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
    end

    it 'Reader node should not halt the execution' do
      entities = []
      ENTITY_COUNT.times do
        entity = create_entity(module_id, entity_args)
        entities << entity
      end
      workflow = create_schedule_workflow_with_reader(Workspace.current.display_id, module_id)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      entities.each do |entity|
        entity.reload
        expect(entity.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        assert entity.notes.last.body.include?('hello') if module_name != 'configitem'
      end
    end
  end
end

RSpec.shared_examples :ScheduledWorkflowCallback do |module_name:|
  include TicketHelper
  include WorkflowsHelper
  include Workflow::FunctionalDataUtil
  include ScheduledWorkflowHelper

  ENTITY_COUNT = 1

  setup :activate_authlogic

  module_id = Workflow::WF_MODULES_LIST[module_name]
  let(:module_name) { module_name }

  before(:each) do
    login_admin
    Account.current.workflows.destroy_all

    allow_any_instance_of(User).to receive(:system_user?).and_return(true)
    allow_any_instance_of(Workflow::Log).to receive(:set_central_properties).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:event_matches?).and_return(true)
    allow_any_instance_of(Workflow::Log).to receive(:push_to_central_v2).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
    allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
    allow_any_instance_of(Helpdesk::SlaDetail).to receive(:override_bhrs).and_return(false)
  end

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    ActsAsTenant.current_tenant = @account
    @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current

    @account.features.workflow.create
    @account.enable_workflow_apps!
  end

  def create_schedule_workflow_with_web_request(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_with_web_request_hash(workspace_id, module_id)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_with_expression_web_request(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_with_expression_web_request_hash(workspace_id, module_id)
    create_consolidated_workflow(workflow_hash)
  end

  def create_schedule_workflow_with_multi_web_request(workspace_id, module_id)
    workflow_hash = get_schedule_workflow_with_multi_web_request_hash(workspace_id, module_id)
    create_consolidated_workflow(workflow_hash)
  end

  context "Scheduled Workflow callback Behavioral tests - #{module_name}" do
    it 'Webrequest node should not halt the execution' do
      entities = []
      1.times do
        entity = create_entity(module_id)
        entities << entity
      end
      process_id = SecureRandom.uuid
      allow(Current).to receive(:wf_jid).and_return(process_id)
      workflow = create_schedule_workflow_with_web_request(Workspace.current.display_id, module_id)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      entities.each do |entity|
        expect(entity.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        source_type = get_source_type(module_id)
        params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                        metadata: { entity_id: 'INC-2', timestamp: 1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                    preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                    node_id: workflow.events.second.nodes.first.id, source: entity.display_id, source_type: source_type,
                                                    request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
        payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: entity.display_id, source_type: source_type, node_id: 1 }
        webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
        allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

        Sidekiq::Testing.inline! do
          post :handle_webrequest, params: construct_params(params_hash)[:params]
        end
        expect(entity.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end
    end
    it "Webrequest node should not halt the execution, redis key check - #{module_name}" do
      entities = []
      1.times do
        entity = create_entity(module_id)
        entities << entity
      end
      process_id = SecureRandom.uuid
      allow(Current).to receive(:wf_jid).and_return(process_id)
      workflow = create_schedule_workflow_with_web_request(Workspace.current.display_id, module_id)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      entities.each do |entity|
        expect(entity.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        source_type = get_source_type(module_id)
        params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                        metadata: { entity_id: 'INC-2', timestamp: 1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                    preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                    node_id: workflow.events.second.nodes.first.id, source: entity.display_id, source_type: source_type,
                                                    request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
        payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: entity.display_id, source_type: source_type, node_id: 1 }
        webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
        allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

        Sidekiq::Testing.inline! do
          post :handle_webrequest, params: construct_params(params_hash)[:params]
        end
        expect(BaseRedis.key_exists?(redis_key)).to be_falsey
        expect(entity.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end
    end
    it "Multiple Webrequest node should not halt the execution - #{module_name}" do
      entities = []
      1.times do
        entity = create_entity(module_id)
        entities << entity
      end
      process_id = SecureRandom.uuid
      allow(Current).to receive(:wf_jid).and_return(process_id)
      workflow = create_schedule_workflow_with_multi_web_request(Workspace.current.display_id, module_id)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      entities.each do |entity|
        source_type = get_source_type(module_id)
        params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                        metadata: { entity_id: 'INC-2', timestamp: 1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                    preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                    node_id: workflow.events.second.nodes.first.id, source: entity.display_id, source_type: source_type,
                                                    request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
        payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: entity.display_id, source_type: source_type, node_id: 1 }
        webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
        allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

        Sidekiq::Testing.inline! do
          post :handle_webrequest, params: construct_params(params_hash)[:params]
        end
        expect(entity.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])

        params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                        metadata: { entity_id: 'INC-2', timestamp: 1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                    preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.last.id,
                                                    node_id: workflow.events.last.nodes.first.id, source: entity.display_id, source_type: source_type,
                                                    request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
        payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: entity.display_id, source_type: source_type, node_id: 1 }
        webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
        allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

        Sidekiq::Testing.inline! do
          post :handle_webrequest, params: construct_params(params_hash)[:params]
        end
        expect(entity.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      end
    end
    it "Expression node output should be captured properly after webrequest and action nodes - #{module_name}" do
      allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
      entities = []
      1.times do
        entity = create_entity(module_id)
        entities << entity
      end
      process_id = SecureRandom.uuid
      allow(Current).to receive(:wf_jid).and_return(process_id)

      workflow = create_schedule_workflow_with_expression_web_request(Workspace.current.display_id, module_id)
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      entities.each do |entity|
        source_type = get_source_type(module_id)
        params_hash = { data: { data: { is_callback: true, response_status: 200, response_headers: { key: 'value' }, response_body: { text1: 'ABC' },
                                        metadata: { entity_id: 'INC-2', timestamp: 1595013053393, start_time: '17 Jul 2020 19:10:51', success: 'true', end_time: '17 Jul 2020 19:10:53',
                                                    preview_code: 'ticket_1_60007', workflow_id: workflow.id, event_context_request: true, next_event_id: workflow.events.second.id,
                                                    node_id: workflow.events.second.nodes.first.id, source: entity.display_id, source_type: source_type,
                                                    request_id: UUIDTools::UUID.timestamp_create.hexdigest, wf_jid: process_id, new_request: true } } } }
        payload = { iss: 'wf_webrequest', exp: (Time.now.utc + 100.minutes).to_i, source: entity.display_id, source_type: source_type, node_id: 1 }
        webrequest_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('wf_webrequest'))
        allow(AuthHelper).to receive(:check_jwt_format).and_return(webrequest_auth_token)

        Sidekiq::Testing.inline! do
          post :handle_webrequest, params: construct_params(params_hash)[:params]
        end
        expect(entity.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        # assert ticket.notes.last.body.include?('20')
      end
    end
  end
end

RSpec.describe Workflow::ProcessExecution, type: :worker do
  include TicketHelper
  include WorkflowsHelper
  include Itil::BoLegoHelper
  include Workflow::FunctionalDataUtil

  describe '#perform' do
    let(:account) { @account }
    let(:user) { User.first }
    let(:ticket) { create_ticket }

    let(:args) do
      {
        mod_class: 'Helpdesk::Ticket',
        acts_as_tenant: true,
        portal_id: nil,
        wf_event_trigger_ids: nil,
        system_trigger: false,
        current_events: {
          'ff_date01' => ['2025-05-16T00:00:00+05:30', '2025-05-22T00:00:00+05:30'],
          'due_by' => ['2025-05-29T11:14:18+05:30', '2025-05-29T11:14:35+05:30'],
          'ticket_action' => 'update',
          'incident' => 'update'
        },
        current_transaction: 'update',
        mod_id: ticket.id,
        mod_display_id: ticket.display_id,
        user_id: user.id,
        current_user_id: user.id
      }.with_indifferent_access
    end

    before do
      ActsAsTenant.current_tenant = account
      allow(Account).to receive(:current).and_return(account)
      allow(Current).to receive(:wf_process_id).and_return(nil)
      allow(Current).to receive(:wf_jid).and_return('ced4c7cee865117618fa5e1c')
      allow(ActiveRecord::Base).to receive(:const_get).with('Helpdesk::Ticket').and_return(Helpdesk::Ticket)
      allow(ActiveRecord::Base).to receive(:const_get).and_call_original
      allow(Helpdesk::Ticket).to receive(:find).with(ticket.id).and_return(ticket)
      allow(account).to receive_message_chain(:all_users, :where, :find_by).and_return(user)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:is_ticket_create?).and_return(false)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:system_triggered?).and_return(false)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:set_current_entity)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:allow_wfs_to_execute_for_other_events?).and_return(true)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:event_trigger_action)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:set_workspace_events)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:auto_reply)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:print_execution_count)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:clear_approval_status_if_set)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:construct_approval_meta)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:invoke_bulk_approval_group_creation)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:save_task)
    end

    it 'executes without raising error and do some action' do
      original_updated_at = ticket.updated_at
      expect do
        described_class.new.perform(args)
      end.not_to raise_error
      updated_ticket = ticket.reload
      expect(updated_ticket.updated_at).to eq original_updated_at
      expect(updated_ticket.status).to eq(2)
    end
  end
end
