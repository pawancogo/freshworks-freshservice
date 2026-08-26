# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Webrequest/ Orhcestration Seamless Workflow Execution (Comprehensive)', type: :worker do
  include TicketHelper
  include WorkflowsHelper
  include AgentHelper
  include WorkspaceHelper
  include UsersHelper
  include S3Helper
  include WebrequestOrchestrationSpecHelper
  include LegoBusinessObjectHelper
  include LegoRecordStoreHelper

  setup :activate_authlogic

  before_all do
    @account ||= create_test_account
    @account.make_current
    ActsAsTenant.current_tenant = @account
    @workspace = Workspace.primary_workspace
    @workspace.make_current

    @user = add_new_user(@account, name: 'Mark')
    @agent = User.find_by(email: 'sample@freshservice.com')
    @performer = @account.system_user_from_cache
    @user.make_current
    @lego_store = LegoRecordStore.new
    @business_object = populate_locations_bo(
      records: [
        { location_id: 1, name: 'New York HQ', city: 'New York', priority_level: 'high', region: 'East' },
        { location_id: 2, name: 'Austin Branch', city: 'Austin', priority_level: 'normal', region: 'Central' },
        { location_id: 3, name: 'SF Data Center', city: 'San Francisco', priority_level: 'high', region: 'West' }
      ],
      title: 'Locations'
    )
    S3Helper.enable_s3_stubs
  end

  before(:each) do
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:er_subflows?).and_return(true)
    allow(@account).to receive(:er_wf_execution_job_id?).and_return(true)
    allow(@account).to receive(:wf_seamless_exe?).and_return(true)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    allow(@account).to receive(:priority_matrix_enabled?).and_return(false)
    allow(NewRelic::Agent).to receive(:notice_error)
  end

  after(:each) do
    Thread.current[:scenario_action_log] = nil
    RequestStore.clear!
  end

  describe 'Webrequest Node with Hidden Event and Callback Resumption' do
    context 'POSITIVE: Single webrequest with success callback' do
      it 'executes webrequest, pauses at hidden event, receives callback, resumes and updates ticket' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Web request workflow')
        workflow.update!(status: Workflow::STATES[:active])
        node = workflow.nodes.find_by(wf_node: 55001)
        hidden_event = workflow.events.find_by(wf_node: 2)
        reader_node = workflow.nodes.find_by(wf_node: 60001)
        reader_node.data[:evaluate_on] = @business_object.id
        reader_node.save!
        setup_lego_stubs(@lego_store)
        Current.wf_jid = SecureRandom.uuid
        mock_webrequest_http_success(202)
        setup_common_webrequest_mocks
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1, subject: 'Test Webrequest Seamless',
            description: 'Testing webrequest with hidden event and callback',
            requester_id: @user.id, responder_id: @agent.id
          )
        end
        ticket.reload
        expect(ticket).to be_persisted
        assert_workflow_paused(ticket, hidden_event.id)
        assert_ticket_attribute_changed(ticket, :priority, 1)
        assert_s3_files_before_resumption(['event_context'])
        ctx = capture_workflow_context_ids
        RequestStore.clear!
        callback = build_webrequest_callback_data(
          workflow_id: workflow.id,
          node_id: node.id,
          wf_process_id: ctx[:wf_process_id],
          wf_jid: ctx[:wf_jid],
          next_event_id: hidden_event.id,
          source: ticket.display_id,
          success: true,
          response_body: { success: true, processed: true, external_ref: 'EXT-456'},
          status_code: 200
        )
        store_and_execute_callback(callback, @account.id, ctx[:wf_event_trigger_ids], :webrequest)
        ticket.reload
        assert_ticket_attribute_changed(ticket, :priority, 3)
        expect(ticket.description).to include('New York HQ')
        expect(ticket.notes.count).to eq(1)
        notes = ticket.notes&.map { |n| n.note_body.full_text }
        expect(notes.first).to include('New York').and include('EXT-456')
      end

      it 'Parse the webrequest response' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Multi Node combinations')
        workflow.update!(status: Workflow::STATES[:active])
        node = workflow.nodes.find_by(wf_node: 55001)
        hidden_event = workflow.events.find_by(wf_node: 2)
        Current.wf_jid = SecureRandom.uuid
        mock_webrequest_http_success(202)
        setup_common_webrequest_mocks
        captured_body = {}
        allow_any_instance_of(ActsAs::Form::EvalservHttpMethods).to receive(:evalserv_post_method).and_wrap_original do |_, _, body|
          captured_body = body
          OpenStruct.new(status: 200, body: '{"result":"octaveEXT-456"}')
        end
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1, subject: 'Test Webrequest Seamless',
            description: 'Testing webrequest with hidden event and callback',
            requester_id: @user.id, responder_id: @agent.id
          )
        end
        ticket.reload
        expect(ticket).to be_persisted
        assert_workflow_paused(ticket, hidden_event.id)
        assert_ticket_attribute_changed(ticket, :priority, 1)
        ctx = capture_workflow_context_ids
        RequestStore.clear!
        callback = build_webrequest_callback_data(
          workflow_id: workflow.id,
          node_id: node.id,
          wf_process_id: ctx[:wf_process_id],
          wf_jid: ctx[:wf_jid],
          next_event_id: hidden_event.id,
          source: ticket.display_id,
          success: true,
          response_body: { success: true, processed: true, external_ref: 'EXT-456', bills: { bills1: 'octave'}},
          status_code: 200
        )
        store_and_execute_callback(callback, @account.id, ctx[:wf_event_trigger_ids], :webrequest)
        ticket.reload
        expect(captured_body[:operand_values]).to eq({'P1.root.bills.bills1' => 'octave', 'P1.root.external_ref' => 'EXT-456'})
        expect(ticket.description).to include('octaveEXT-456')
      end

      it 'Parse the multi webrequest response' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Multi Webrequest workflows')
        workflow.update!(status: Workflow::STATES[:active])
        node = workflow.nodes.find_by(wf_node: 55001)
        hidden_event = workflow.events.find_by(wf_node: 2)
        Current.wf_jid = SecureRandom.uuid
        mock_webrequest_http_success(202)
        setup_common_webrequest_mocks
        ticket = Sidekiq::Testing.inline! do
          group = Group.find(3)
          create_ticket_with_workflow({
            priority: 1,
            subject: 'System down',
            group_id: '3',
            requester_id: @user.id,
            responder_id: @agent.id
          }, group
          )
        end
        ticket.reload
        expect(ticket).to be_persisted
        assert_workflow_paused(ticket, hidden_event.id)
        assert_ticket_attribute_changed(ticket, :priority, 1)
        ctx = capture_workflow_context_ids
        RequestStore.clear!
        callback = build_webrequest_callback_data(
          workflow_id: workflow.id,
          node_id: node.id,
          wf_process_id: ctx[:wf_process_id],
          wf_jid: ctx[:wf_jid],
          next_event_id: hidden_event.id,
          source: ticket.display_id,
          success: true,
          response_body: { success: true, processed: true, external_ref: 'EXT-456', bills: { bills1: 'octave'}},
          status_code: 200
        )
        store_and_execute_callback(callback, @account.id, ctx[:wf_event_trigger_ids], :webrequest)
        node2 = workflow.nodes.find_by(wf_node: 55002)
        hidden_event2 = workflow.events.find_by(wf_node: 3)
        assert_workflow_paused(ticket, hidden_event2.id)
        expect(ticket.description).to eq('EXT-456')
        RequestStore.clear!
        callback = build_webrequest_callback_data(
          workflow_id: workflow.id,
          node_id: node2.id,
          wf_process_id: ctx[:wf_process_id],
          wf_jid: ctx[:wf_jid],
          next_event_id: hidden_event2.id,
          source: ticket.display_id,
          success: true,
          response_body: { success: true, processed: true, external_ref: 'EXT-456', 'bills': [
              {
                'bill1': '123'
              }
            ]},
          status_code: 200
        )
        store_and_execute_callback(callback, @account.id, ctx[:wf_event_trigger_ids], :webrequest)
        expect(ticket.reload.description).to include('123')
      end
    end

    context 'NEGATIVE: Private IP address blocked' do
      it 'blocks requests to private IP addresses' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Web request workflow Invalid IP address')
        workflow.update!(status: Workflow::STATES[:active])
        setup_common_webrequest_mocks

        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Invalid URL', requester_id: @user.id)
        end

        ticket.reload
        expect(ticket.blocked?).to eq(false)
      end
    end

    context 'NEGATIVE: OSR configuration not found' do
      it 'fails when OSR config is missing' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Web request workflow Invalid OSR Config')
        workflow.update!(status: Workflow::STATES[:active])
        setup_common_webrequest_mocks

        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Missing OSR', requester_id: @user.id)
        end

        ticket.reload
        expect(ticket.blocked?).to eq(false)
      end
    end

    context 'NEGATIVE: Invalid JSON in request body' do
      it 'fails when request body contains invalid JSON' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Web request workflow Invalid JSON')
        workflow.update!(status: Workflow::STATES[:active])
        setup_common_webrequest_mocks

        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Invalid JSON', requester_id: @user.id)
        end

        ticket.reload
        expect(ticket.blocked?).to eq(false)
      end
    end

    context 'NEGATIVE: Metering limit exceeded' do
      it 'blocks execution when transaction limit exceeded' do
        workflows = Workflow::WfBase.where(name: ['[TEST] Multi Node combinations', '[TEST] Set medium priority'])
        workflows.update_all(status: Workflow::STATES[:active])

        mock_webrequest_http_success(202)
        setup_metering_limit_exceeded

        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Limit Exceeded', requester_id: @user.id)
        end

        ticket.reload
        expect(ticket.blocked?).to eq(false)
        assert_ticket_attribute_changed(ticket, :priority, 2)
      end
    end

    context 'NEGATIVE: HTTP timeout during request' do
      it 'handles timeout gracefully and logs error' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Web request workflow')
        workflow.update!(status: Workflow::STATES[:active])
        reader_node = workflow.nodes.find_by(wf_node: 60001)
        reader_node.data[:evaluate_on] = @business_object.id
        reader_node.save!
        setup_lego_stubs(@lego_store)

        mock_timeout
        setup_common_webrequest_mocks

        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Timeout Test', requester_id: @user.id)
        end
        expect(NewRelic::Agent).to have_received(:notice_error).with(
          instance_of(Workflow::Exceptions::Webrequest::UnexpectedError))
        expect(ticket.blocked?).to eq(false)
      end
    end
  end

  describe 'Orchestration Node with Hidden Event and Callback Resumption' do
    context 'POSITIVE: Single orchestration with success' do
      it 'executes orchestration with full resumption flow' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Orchestration workflow')
        workflow.update!(status: Workflow::STATES[:active])
        node = workflow.nodes.find_by(wf_node: 70001)
        hidden_event = workflow.events.find_by(wf_node: 2)
        reader_node = workflow.nodes.find_by(wf_node: 60001)
        reader_node.data[:evaluate_on] = @business_object.id
        reader_node.save!
        setup_lego_stubs(@lego_store)
        Current.wf_jid = SecureRandom.uuid
        mock_orchestration_apps([:gsuite])
        mock_orchestration_http_success(200)
        setup_common_orchestration_mocks
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            status: 2,
            subject: 'Test Orch Seamless',
            description: 'Testing orchestration with full resumption',
            requester_id: @user.id,
            responder_id: @agent.id
          )
        end
        ticket.reload
        expect(ticket).to be_persisted
        assert_workflow_paused(ticket, hidden_event.id)
        assert_ticket_attribute_changed(ticket, :priority, 1)
        assert_s3_files_before_resumption(['event_context'])
        ctx = capture_workflow_context_ids
        RequestStore.clear!

        callback = build_orchestration_callback_data(
          workflow_id: workflow.id,
          node_id: node.id,
          source: ticket.display_id,
          next_event_id: hidden_event.id,
          observer_doer_id: @performer.id,
          wf_process_id: ctx[:wf_process_id],
          wf_jid: ctx[:wf_jid],
          status_code: 202
        )

        store_and_execute_callback(callback, @account.id, ctx[:wf_event_trigger_ids], :orchestration)
        ticket.reload
        assert_ticket_attribute_changed(ticket, :priority, 3)
        expect(ticket.description).to include('New York HQ')
      end
    end

    context 'POSITIVE: Error callback with fallback' do
      it 'dont execute the action as the condition mismatch' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Orchestration workflow')
        workflow.update!(status: Workflow::STATES[:active])
        node = workflow.nodes.find_by(wf_node: 70001)
        hidden_event = workflow.events.find_by(wf_node: 2)
        reader_node = workflow.nodes.find_by(wf_node: 60001)
        reader_node.data[:evaluate_on] = @business_object.id
        reader_node.save!
        setup_lego_stubs(@lego_store)
        Current.wf_jid = SecureRandom.uuid
        mock_orchestration_apps([:gsuite])
        mock_orchestration_http_success(200)
        setup_common_orchestration_mocks
        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            status: 2,
            subject: 'Test Orch Seamless',
            description: 'Testing orchestration with full resumption',
            requester_id: @user.id,
            responder_id: @agent.id
          )
        end
        ticket.reload
        expect(ticket).to be_persisted
        assert_workflow_paused(ticket, hidden_event.id)
        assert_ticket_attribute_changed(ticket, :priority, 1)
        assert_s3_files_before_resumption(['event_context'])
        ctx = capture_workflow_context_ids
        RequestStore.clear!

        callback = build_orchestration_callback_data(
          workflow_id: workflow.id,
          node_id: node.id,
          source: ticket.display_id,
          next_event_id: hidden_event.id,
          observer_doer_id: @performer.id,
          wf_process_id: ctx[:wf_process_id],
          wf_jid: ctx[:wf_jid],
          status_code: 500
        )

        store_and_execute_callback(callback, @account.id, ctx[:wf_event_trigger_ids], :orchestration)
        ticket.reload
        assert_ticket_attribute_changed(ticket, :priority, 1)
        expect(ticket.description).to eq('Testing orchestration with full resumption')
      end
    end

    context 'NEGATIVE: App not installed' do
      it 'fails gracefully when app is not installed' do
        workflows = Workflow::WfBase.where(name: ['[TEST] Orchestration workflow with disabled', '[TEST] Set medium priority'])
        workflows.update_all(status: Workflow::STATES[:active])

        mock_uninstalled_app
        setup_common_orchestration_mocks

        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            status: 2,
            subject: 'Test Orch Seamless',
            description: 'Testing orchestration with full resumption',
            requester_id: @user.id,
            responder_id: @agent.id
          )
        end

        ticket.reload
        expect(Current.wf_locked).to eq(nil)
        assert_ticket_attribute_changed(ticket, :priority, 2)
      end
    end

    context 'NEGATIVE: App disabled' do
      it 'fails gracefully when app is disabled' do
        workflows = Workflow::WfBase.where(name: ['[TEST] Orchestration workflow with disabled', '[TEST] Set medium priority'])
        workflows.update_all(status: Workflow::STATES[:active])

        mock_disabled_app('gsuite_-_orch')
        setup_common_orchestration_mocks

        ticket = Sidekiq::Testing.inline! do
          create_ticket(
            priority: 1,
            status: 2,
            subject: 'Test Orch Seamless',
            description: 'Testing orchestration with full resumption',
            requester_id: @user.id,
            responder_id: @agent.id
          )
        end

        ticket.reload
        expect(Current.wf_locked).to eq(nil)
        assert_ticket_attribute_changed(ticket, :priority, 2)
      end
    end

    context 'NEGATIVE: Missing required parameters' do
      it 'fails when required parameters are missing' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Orchestration workflow')
        workflow.update!(status: Workflow::STATES[:active])

        mock_app_with_required_params('gsuite_-_orch', 'createUser', %w[first_name primary_email])
        setup_common_orchestration_mocks
        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Missing Params', requester_id: @user.id)
        end
        ticket.reload
        expect(Current.wf_locked).to eq(nil)
      end
    end

    context 'NEGATIVE: HTTP timeout' do
      it 'handles timeout gracefully' do
        workflow = Workflow::WfBase.find_by(name: '[TEST] Orchestration workflow')
        workflow.update!(status: Workflow::STATES[:active])

        mock_orchestration_apps([:gsuite])
        mock_timeout
        setup_common_orchestration_mocks

        ticket = Sidekiq::Testing.inline! do
          create_ticket(priority: 1, subject: 'Timeout Test', requester_id: @user.id)
        end

        ticket.reload
        expect(NewRelic::Agent).to have_received(:notice_error).with(
          instance_of(Workflow::Exceptions::Orchestration::UnexpectedError))
      end
    end
  end

  private

  def create_ticket_with_workflow(attributes = {}, group = nil)
    Sidekiq::Testing.inline! do
      create_ticket(attributes, group)
    end
  end
end
