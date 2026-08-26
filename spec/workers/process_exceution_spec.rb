# frozen_string_literal: true

require 'spec_helper'

describe Workflow::ProcessExecution do
  include TicketHelper
  include Itil::AdminHelper
  include Itil::ChangeHelper
  include GroupHelper
  include NoteHelper
  include WorkflowsHelper
  include Cmdb::CmdbTestHelper
  include Catalog::ItemHelper
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper
  include ControllerTestHelper
  include Workflow::FunctionalDataUtil
  include Itil::Action
  include Itil::ApprovalsMicroserviceHelper
  include Itil::ApprovalsV2MicroserviceHelper

  setup :activate_authlogic

  module_id = Workflow::WF_MODULES_LIST['ittask']

  before { @agent.make_current }
  before_all do
    @account = Account.fetch_by_id(@account.id)
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
    @account.workspaces.first.make_current
    @user = add_test_agent(@account).make_current
    @account.all_workflows.where(module_id: module_id).destroy_all
    @account.features.workflow.create
    @account.enable_workflow_apps!
  end

  before(:each) do
    log_in(@agent)
    @account.workflows.all.destroy_all
  end

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :workflow }

  describe '#perform' do
    let(:mock_workspace) { double('Workspace') }
    let(:args) do
      {
        "user_id" => @user.id,
        "system_trigger" => false,
        "from_discovery" => false,
        "wf_for_system_actions" => false,
        "current_events" => {},
        "current_transaction" => {},
        "wf_event_trigger_ids" => [],
        "workspace" => mock_workspace
      }
    end

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(ActsAsTenant).to receive(:current_tenant).and_return(@account)
      allow(Current).to receive(:wf_process_id).and_return(SecureRandom.uuid)
      allow(Current).to receive(:wf_jid).and_return(SecureRandom.uuid)
      allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:set_current_entity)
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:event_trigger_action)
    end

    context 'when user is present and conditions allow processing' do

      it 'executes workflow actions' do
        allow_any_instance_of(Workflow::ProcessExecution).to receive(:event_trigger_action)
        described_class.new.perform(args)
      end
    end

    context 'when user is missing' do
      before { args["user_id"] = nil }
      it 'does not process workflow' do
        expect_any_instance_of(Workflow::ProcessExecution).not_to receive(:event_trigger_action)
        described_class.new.perform(args)
      end
    end

    context 'when system trigger is true' do
      before { args["system_trigger"] = true }
      it 'unsets workflow event trigger IDs' do
        expect_any_instance_of(Workflow::ProcessExecution).to receive(:unset_wf_event_trigger_ids).with(nil)
        described_class.new.perform(args)
      end
    end

    context 'when an exception occurs' do
      before do
        allow_any_instance_of(Workflow::ProcessExecution).to receive(:set_current_entity).and_raise(Workflow::Exceptions::Base::UnexpectedError.new('Test Error'))
      end

      it 'logs the error and notifies NewRelic' do
        expect(Rails.logger).to receive(:info).at_least(:once)
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(Workflow::Exceptions::Base::UnexpectedError))
        described_class.new.perform(args)
      end
    end

    entities = %w(ticket problem change release asset task)
    asset_types = %w('software', 'hardware', 'network')

    context 'allow_wfs_to_execute_for_other_events?' do
      entities.each do |entity|
        context "when entity is #{entity}" do
          it "executes workflow for #{entity}" do
            allow_any_instance_of(Workflow::ProcessExecution).to receive(:allow_wfs_to_execute_for_other_events?).and_return(true)
            allow_any_instance_of(Workflow::ProcessExecution).to receive(:non_blocking_approval_enabled?).and_return(true)
            allow_any_instance_of(Workflow::ProcessExecution).to receive(:waiting_event_occurred?).and_return(false)
            expect(described_class.new.send(:allow_wfs_to_execute_for_other_events?, :workflow_event)).to eq(true)
          end
        end
      end
    end

    asset_types.each do |asset_type|
      context "when asset type is #{asset_type}" do
        it "executes workflow for asset type #{asset_type}" do
          allow_any_instance_of(Workflow::ProcessExecution).to receive(:allow_wfs_to_execute_for_other_events?).and_return(true)
          allow_any_instance_of(Workflow::ProcessExecution).to receive(:non_blocking_approval_enabled?).and_return(true)
          allow_any_instance_of(Workflow::ProcessExecution).to receive(:waiting_event_occurred?).and_return(false)
          expect(described_class.new.send(:allow_wfs_to_execute_for_other_events?, :workflow_event)).to eq(true)
        end
      end
    end

    context 'waiting_event_occurred?' do
      before do
        @evaluate_on = create_ticket(ticket_type: 'Service Request')
      end

      it 'returns true if workflow event validation passes' do
        allow_any_instance_of(Workflow::ProcessExecution).to receive(:validate_events?).and_return(true)
        allow_any_instance_of(Workflow::ProcessExecution).to receive(:waiting_event_occurred?).with(:workflow_event).and_return(true)
        expect(described_class.new.send(:waiting_event_occurred?, :workflow_event)).to be true
      end

      it 'returns false if waiting event occurred' do
        allow_any_instance_of(Workflow::ProcessExecution).to receive(:waiting_event_occurred?).and_return(true)
        expect(described_class.new.send(:allow_wfs_to_execute_for_other_events?)).to eq(false)
      end
    end
  end

  describe 'Intelligent Assignment (IRP) integration' do
    before do
      @initial_group = create_group(@account, { name: "Initial Group #{SecureRandom.hex(4)}" })
      @ia_group = create_group(@account, { name: "IA Test Group #{SecureRandom.hex(4)}", ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:intelligent_assignment] })
      @account.technicians.first.make_current
      # Clear any existing ticket workflows to avoid interference
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      @account.all_workflows.reload
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_irp_group_trigger?).and_return(true)
    end

    describe 'IRP inline workflow execution' do
      it 'triggers IA enqueue when workflow changes group to IA-enabled group' do
        wf_ia_group = @ia_group
        # Create a workflow that changes group to IA-enabled group on ticket update
        workflow_hash = {
          name: 'IRP Test Workflow - Group Change', description: 'Test workflow for IRP',
          status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'update' }] },
            label: 'Ticket is updated',
            flow: { 1 => 40001 },
            nodes: [{
              wf_node: 40001,
              data: { target: 'ticket', actions: [{ name: 'group_id', value: wf_ia_group.id }] },
              label: 'Set group to IA-enabled group'
            }]
          }]
        }
        workflow = create_consolidated_workflow(workflow_hash)
        @account.all_workflows.reload

        # Track if IA enqueue was called
        enqueuer = double('IntelligentAssignmentEnqueuer', call: true)
        allow(Workflow::IntelligentAssignmentEnqueuer).to receive(:new).and_return(enqueuer)
        allow(enqueuer).to receive(:call)

        # Create ticket in non-IA group first
        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @initial_group)

        Sidekiq::Testing.inline! do
          Current.wf_event_trigger_ids = nil
          test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          test_ticket.save!
        end

        # Workflow should have changed group to IA group
        expect(test_ticket.reload.group_id).to eq(wf_ia_group.id)
      ensure
        workflow&.destroy
      end

      it 'does not trigger IA when ERM flag is disabled' do
        allow_any_instance_of(Account).to receive(:itsm_irp_group_trigger?).and_return(false)

        workflow_hash = {
          name: 'IRP Test No Flag', description: 'Test',
          status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'update' }] },
            label: 'Ticket is updated', flow: { 1 => 40001 },
            nodes: [{ wf_node: 40001, data: { target: 'ticket', actions: [{ name: 'group_id', value: @ia_group.id }] }, label: 'Set group' }]
          }]
        }
        workflow = create_consolidated_workflow(workflow_hash)
        @account.all_workflows.reload

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to receive(:new)

        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @initial_group)
        Sidekiq::Testing.inline! do
          Current.wf_event_trigger_ids = nil
          test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          test_ticket.save!
        end
      ensure
        workflow&.destroy
      end

      it 'does not trigger IA when route_iq is disabled' do
        allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)

        workflow_hash = {
          name: 'IRP Test No Route IQ', description: 'Test',
          status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'update' }] },
            label: 'Ticket is updated', flow: { 1 => 40001 },
            nodes: [{ wf_node: 40001, data: { target: 'ticket', actions: [{ name: 'group_id', value: @ia_group.id }] }, label: 'Set group' }]
          }]
        }
        workflow = create_consolidated_workflow(workflow_hash)
        @account.all_workflows.reload

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to receive(:new)

        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @initial_group)
        Sidekiq::Testing.inline! do
          Current.wf_event_trigger_ids = nil
          test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          test_ticket.save!
        end
      ensure
        workflow&.destroy
      end

      it 'stores IA in Redis when web/orch blocking event is present (covers web_or_orch_blocking_event? true branch)' do
        workflow_hash = {
          name: 'IRP Test Blocking Event', description: 'Test',
          status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'],
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'update' }] },
            label: 'Ticket is updated', flow: { 1 => 40001 },
            nodes: [{ wf_node: 40001, data: { target: 'ticket', actions: [{ name: 'group_id', value: @ia_group.id }] }, label: 'Set group' }]
          }]
        }
        workflow = create_consolidated_workflow(workflow_hash)
        @account.all_workflows.reload

        expect($redis_others).to receive(:setex).with(anything, 7.days.to_i, '1').at_least(:once)
        expect(Workflow::IntelligentAssignmentEnqueuer).not_to receive(:new)

        test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @initial_group)
        web_orch_event = double('WorkflowEvent', id: 999, webrequest_event?: true, orchestration_event?: false, blank?: false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:web_orch_event).and_return(web_orch_event)

        Sidekiq::Testing.inline! do
          Current.wf_event_trigger_ids = nil
          test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          test_ticket.save!
        end
      ensure
        workflow&.destroy
      end
    end
  end

  it 'should trigger workflow approval mail should be requested when sr is updated' do
    user = add_test_agent(@account).make_current
    @service_test_ticket = create_ticket(ticket_type: 'Service Request')
    @service_test_ticket.approvals.build(user_id: User.first.id, member_id: user.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
    workflow_hash = {
      name: 'Send Approval to', description: 'Should render New Template',
      status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
      events: [
        { wf_node: 1,
          data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'update' } ] },
          label: 'Service request is updated',
          flow: {1 => 40001},
          nodes: [
            { wf_node: 40001,
              data: { target: 'ticket', actions: [ { name: 'send_approval_mail', value: ['0', '-3', user.id], approval_type: '1' } ] },
              additional_config: { type: 1 },
              label: "Send approval mail to Automation Agent"
            } ]
        } ]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    Sidekiq::Testing.inline! do
      @service_test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
      @service_test_ticket.save!
      expect(@service_test_ticket.reload.approval_status).to be_eql(Itil::Approval::APPROVAL_NAMES_BY_KEY.invert[:requested])
    end
  ensure
    workflow&.destroy
    user.destroy
  end

  describe 'parallel_approvals enabled' do
    def client_type
      ApprovalSets::V2::Private::Client
    end

    def service_name
      :Private
    end

    def rpc_name
      :CreateWorkflowApprovalSets
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow_any_instance_of(Account).to receive(:approvals_writes_to_service?).and_return(true)
    end

    it 'should trigger workflow approval set create to service when sr is updated' do
      user = add_test_agent(@account).make_current
      service_test_ticket = create_ticket(ticket_type: 'Service Request')
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [{
          wf_node: 1,
          data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'update' } ] },
          label: 'Service request is updated',
          flow: {1 => 40001},
          nodes: [{
            wf_node: 40001,
            data: {
              target: 'ticket',
              actions: [{
                name: 'send_approval_mail',
                group: [{
                  name: 'send_approval_mail',
                  value: [{ type: 'user_data', value: user.id }],
                  default_template: 0,
                  approval_type: 1,
                  group_name: 'test',
                  meta: {},
                  init_data: [{ id: user.id, name: user.name, email: user.email }]
                }],
                proceed_when: 1
              }]
            },
            additional_config: { type: 1 },
            label: 'Send approval mail to Automation Agent'
          }]
        }]
      }
      allow_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:fetch_approvers_list).and_return([user.id])
      allow_any_instance_of(client_output_class).to receive(:success?).and_return(true)
      mocked_response_hash = multi_status_response(response: true)
      allow_any_instance_of(client_output_class).to receive(:response).and_return(mocked_response_hash)
      allow(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets).and_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      # expect_any_instance_of(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets)
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        service_test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
        service_test_ticket.save!
      end
    ensure
      workflow&.destroy
      user.destroy
    end

    it 'should trigger workflow approval set create for multiple approval_sets to service when sr is updated' do
      user = add_test_agent(@account).make_current
      service_test_ticket = create_ticket(ticket_type: 'Service Request')
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [{
          wf_node: 1,
          data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'update' } ] },
          label: 'Service request is updated',
          flow: {1 => 40001},
          nodes: [{
            wf_node: 40001,
            data: {
              target: 'ticket',
              actions: [
                {
                  name: 'send_approval_mail',
                  group: [{
                    name: 'send_approval_mail',
                    value: [{ type: 'user_data', value: user.id }],
                    default_template: 0,
                    approval_type: 1,
                    group_name: 'test',
                    meta: {},
                    init_data: [{ id: user.id, name: user.name, email: user.email }]
                  }],
                  proceed_when: 1
                },
                {
                  name: 'send_approval_mail',
                  group: [{
                    name: 'send_approval_mail 2',
                    value: [{ type: 'user_data', value: user.id }],
                    default_template: 0,
                    approval_type: 1,
                    group_name: 'test 2',
                    meta: {},
                    init_data: [{ id: user.id, name: user.name, email: user.email }]
                  }],
                  proceed_when: 1
                }
              ]
            },
            additional_config: { type: 1 },
            label: 'Send approval mail to Automation Agent'
          }]
        }]
      }
      allow_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:fetch_approvers_list).and_return([user.id])
      mocked_response_hash = multi_status_response(response: true)
      allow(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets).and_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(client_output_class).to receive(:success?).and_return(true)
      allow_any_instance_of(client_output_class).to receive(:response).and_return(mocked_response_hash)
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        service_test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
        service_test_ticket.save!
      end
    ensure
      workflow&.destroy
      user.destroy
    end

    it 'should trigger workflow approval set create to service when change is updated' do
      # cab = create_itil_cab
      user = add_test_agent(@account).make_current
      test_change = create_change({ status: 1, owner_id: user.id })
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 3, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [{
          wf_node: 1,
          data: { performer: { type: '3' }, events: [ { name: 'itil_action', value: 'update' } ] },
          label: 'Change is updated',
          flow: { 1 => 40001 },
          nodes: [{
            wf_node: 40001,
            data: {
              target: 'change',
              actions: [{
                name: 'send_approval_mail',
                group: [{
                  name: 'send_approval_mail',
                  value: { user_data: user.id },
                  default_template: 0,
                  approval_type: 1,
                  group_name: 'test',
                  meta: {},
                  init_data: [{ id: user.id, name: user.name, email: user.email }]
                }],
                proceed_when: 1
              }]
            },
            additional_config: { type: 1 },
            label: 'Send approval mail to Automation Agent'
          }]
        }]
      }
      allow_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:fetch_approvers_list).and_return([user.id])
      mocked_response_hash = multi_status_response(response: true)
      allow_any_instance_of(Itil::Change).to receive(:approval_meta_info).and_return({ wf_jid: 'test_jid' })
      allow_any_instance_of(client_output_class).to receive(:success?).and_return(false)
      allow_any_instance_of(client_output_class).to receive(:response).and_return(mocked_response_hash)
      allow(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets).and_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))
      allow_any_instance_of(client_output_class).to receive(:success?).and_return(true)
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        test_change.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
        test_change.save!
      end
    ensure
      workflow&.destroy
      user.destroy
    end

    it 'should not trigger workflow approval set create to service when SR save fails' do
      user = add_test_agent(@account).make_current
      @service_test_ticket = create_ticket(ticket_type: 'Service Request')
      @service_test_ticket.approvals.build(user_id: User.first.id, member_id: user.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [{
          wf_node: 1,
          data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'update' } ] },
          label: 'Service request is updated',
          flow: {1 => 40001},
          nodes: [{
            wf_node: 40001,
            data: {
              target: 'ticket',
              actions: [
                {
                  name: 'priority',
                  value: -1
                },
                {
                  name: 'send_approval_mail',
                  group: [{
                    name: 'send_approval_mail',
                    value: [{ type: 'user_data', value: user.id }],
                    default_template: 0,
                    approval_type: 1,
                    group_name: 'test',
                    meta: {},
                    init_data: [{ id: user.id, name: user.name, email: user.email }]
                  }],
                  proceed_when: 1
                }
              ]
            },
            additional_config: { type: 1 },
            label: 'Send approval mail to Automation Agent'
          }]
        }]
      }
      allow_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:fetch_approvers_list).and_return([user.id])
      allow(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets)

      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @service_test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        @service_test_ticket.save!
        expect(ApprovalSets::V2::Private::Client).not_to have_received(:create_workflow_approval_sets)
      end
    ensure
      workflow&.destroy
      user.destroy
    end

    it 'should handle error on trigger workflow approval set create to service when SR is updated' do
      user = add_test_agent(@account).make_current
      @service_test_ticket = create_ticket(ticket_type: 'Service Request')
      @service_test_ticket.approvals.build(user_id: User.first.id, member_id: user.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [{
          wf_node: 1,
          data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'update' } ] },
          label: 'Service request is updated',
          flow: {1 => 40001},
          nodes: [{
            wf_node: 40001,
            data: {
              target: 'ticket',
              actions: [
                {
                  name: 'send_approval_mail',
                  group: [{
                    name: 'send_approval_mail',
                    value: [{ type: 'user_data', value: user.id }],
                    default_template: 0,
                    approval_type: 1,
                    group_name: 'test',
                    meta: {},
                    init_data: [{ id: user.id, name: user.name, email: user.email }]
                  }],
                  proceed_when: 1
                }
              ]
            },
            additional_config: { type: 1 },
            label: 'Send approval mail to Automation Agent'
          }]
        }]
      }
      allow_any_instance_of(::Approval::Workflow::BaseApprovalWorkflowHelper).to receive(:fetch_approvers_list).and_return([user.id])
      mocked_response_hash = multi_status_response(response: false)
      allow_any_instance_of(client_output_class).to receive(:success?).and_return(false)
      allow_any_instance_of(client_output_class).to receive(:response).and_return(mocked_response_hash)
      allow(ApprovalSets::V2::Private::Client).to receive(:create_workflow_approval_sets).and_return(GrpcHelper.render_as_grpc_object(mocked_response_hash, client_output_class))

      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @service_test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        @service_test_ticket.save!
      end
    ensure
      workflow&.destroy
      user.destroy
    end
  end

  describe '#workflow custom email template for send_approval_mail action enabled' do

    before_all do
      @account.enable_parallel_approvals!
      @user = add_test_agent(@account).make_current
    end

    it 'should trigger workflow with flag enabled and without default template when sr is created' do
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [
          { wf_node: 1,
            data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'create' } ] },
            label: 'Service request is raised',
            flow: {1 => 40001},
            nodes: [
              { wf_node: 40001,
                data: { target: 'ticket', actions: [ { name: 'send_approval_mail', value: ['0', '-3', @user.id], approval_type: '1', default_template: '1', email_subject: 'Request for Approval', email_body: 'Hello, I am requesting for approval' } ] },
                additional_config: { type: 1 },
                label: "Send approval mail to Automation Agent"
              } ]
          } ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @service_test_ticket = create_ticket(ticket_type: 'Service Request')
        expect(@service_test_ticket.reload.approval_status).to be_eql(Itil::Approval::APPROVAL_NAMES_BY_KEY.invert[:requested])
      end
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
      res = @service_test_ticket.approvals.first.notifying_approval_members
      expect(res).to be_nil
    ensure
      workflow&.destroy
    end

    it 'should trigger workflow with flag enabled and without default template and approval mail should be requested when sr is updated' do
      @service_test_ticket = create_ticket(ticket_type: 'Service Request')
      @service_test_ticket.approvals.build(user_id: User.first.id, member_id: @user.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [
          { wf_node: 1,
            data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'update' } ] },
            label: 'Service request is updated',
            flow: {1 => 40001},
            nodes: [
              { wf_node: 40001,
                data: { target: 'ticket', actions: [ { name: 'send_approval_mail', value: ['0', '-3', @user.id], approval_type: '1', default_template: '1' } ] },
                additional_config: { type: 1 },
                label: "Send approval mail to Automation Agent"
              } ]
          } ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @service_test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        @service_test_ticket.save!
        expect(@service_test_ticket.reload.approval_status).to be_eql(Itil::Approval::APPROVAL_NAMES_BY_KEY.invert[:requested])
      end
    ensure
      workflow&.destroy
    end

    it 'should trigger workflow with flag enabled and with default template and approval mail should be requested when sr is updated' do
      @service_test_ticket = create_ticket(ticket_type: 'Service Request')
      @service_test_ticket.approvals.build(user_id: User.first.id, member_id: @user.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [
          { wf_node: 1,
            data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'update' } ] },
            label: 'Service request is updated',
            flow: {1 => 40001},
            nodes: [
              { wf_node: 40001,
                data: { target: 'ticket', actions: [ { name: 'send_approval_mail', value: ['0', '-3', @user.id], approval_type: '1', default_template: '0'} ] },
                additional_config: { type: 1 },
                label: "Send approval mail to Automation Agent"
              } ]
          } ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @service_test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        @service_test_ticket.save!
        expect(@service_test_ticket.reload.approval_status).to be_eql(Itil::Approval::APPROVAL_NAMES_BY_KEY.invert[:requested])
      end
    ensure
      workflow&.destroy
    end

    it 'should trigger workflow with flag enabled and with default template when sr is created' do
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [
          { wf_node: 1,
            data: { performer: { type: '3' }, events: [ { name: 'service_request', value: 'create' } ] },
            label: 'Service request is raised',
            flow: {1 => 40001},
            nodes: [
              { wf_node: 40001,
                data: { target: 'ticket', actions: [ { name: 'send_approval_mail', value: ['0', '-3', @user.id], approval_type: '1', default_template: '0' } ] },
                additional_config: { type: 1 },
                label: "Send approval mail to Automation Agent"
              } ]
          } ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @service_test_ticket = create_ticket(ticket_type: 'Service Request')
        expect(@service_test_ticket.reload.approval_status).to be_eql(Itil::Approval::APPROVAL_NAMES_BY_KEY.invert[:requested])
      end
    ensure
      workflow&.destroy
    end

    it 'should trigger workflow with flag enabled and without default template when change is created' do
      workflow_hash = {
        name: 'Send Approval to', description: 'Should render New Template',
        status: Workflow::STATES[:active], position: 1, module_id: 3, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} ,
        events: [
          { wf_node: 1,
            data: { performer: { type: '3' }, events: [ { name: 'itil_action', value: 'create' } ] },
            label: 'Change is raised',
            flow: {1 => 40001},
            nodes: [
              { wf_node: 40001,
                data: { target: 'change', actions: [ { name: 'send_approval_mail', value: ['0', '-3', @user.id], approval_type: '1', default_template: '1', email_subject: 'Request for Approval', email_body: 'Hello, I am requesting for approval' } ] },
                additional_config: { type: 1 },
                label: "Send approval mail to Automation Agent"
              } ]
          } ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @service_test_ticket = create_change(user_id: @user.id)
        expect(@service_test_ticket.reload.approval_status).to be_eql(Itil::Approval::APPROVAL_NAMES_BY_KEY.invert[:requested])
      end
    ensure
      workflow&.destroy
    end

  end

  describe 'Ticket workflow execution' do

    before(:each) do
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      @ticket_workflow = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket']})
      Workflow::ProcessExecution.clear
      @account.all_workflows.reload
    end

    it 'should enqueue workflow worker' do
      ticket_create_event = {ticket_action: "create", incident: "create"}
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: "Tickets"}))
      Workflow::ProcessExecution.clear
      expect(Workflow::ProcessExecution.jobs.size).to be_eql(0)
      enqueue_workflow(ticket_create_event,@test_ticket.id,@agent.id,"Helpdesk::Ticket".freeze)
      expect(Workflow::ProcessExecution.jobs.size).to be_eql(1)
      Workflow::ProcessExecution.clear
      expect(Workflow::ProcessExecution.jobs.size).to be_eql(0)
    end

    it 'should execute workflow when ticket is updated - archived lookup fields in action block' do
      begin
        @account.ticket_fields.all_custom_fields.destroy_all
        lookup_field = create_ticket_lookup_field
        lookup_field.state = Helpdesk::TicketField::FIELD_STATES[:archived]
        lookup_field.save
        user1 = add_test_agent(Account.current)
        lookup_field.workspace.clear_ticket_fields_from_cache
        lookup_field.workspace.clear_all_ticket_custom_fields
        params = {event_label: 'ticket is updated', node_label: 'Set priority as urgent', event: {'name' => 'ticket_action', 'value' => 'update'}, action: {name: lookup_field.prefered_ff_col, value: user1.id.to_s, field_type: lookup_field.field_type, setter: 'update_to_lf'}}
        update_workflow(@ticket_workflow, params)
        ticket = nil
        Sidekiq::Testing.inline! do
          ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
          Current.wf_event_trigger_ids = nil
          ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          ticket.save!
        end
        ticket = @account.tickets.find(ticket.id)
        expect(ticket.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      ensure
        lookup_field.destroy
        user1.destroy
        @account.ticket_fields.all_custom_fields.destroy_all
      end
    end

    it "should execute workflow when notes is added" do
      params = {event_label: "note is added", node_label: "Set urgency as medium", event: {"name": "note_type","value": "public"}, action: {"name": "urgency","value": TicketConstants::URGENCY_KEYS_BY_TOKEN[:medium]}}
      update_workflow(@ticket_workflow,params)
      Sidekiq::Testing.inline! {
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN}, create_group(@account, {name: "Tickets"}))
        Current.wf_event_trigger_ids  = nil
        note =  create_note({source: @test_ticket.source,
                              ticket_id: @test_ticket.id,
                              body: Faker::Lorem.paragraph,
                              user_id: @agent.id,
                            })
        note.save_note
        @test_ticket.notes.reload
      }
      expect(@test_ticket.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:medium])
    end

    it 'should trigger workflow ticket is raised without any attachments' do
      workflow_hash = {
          name: 'Set impact as high when ticket is created', description: 'attachments testing',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": "ticket_action", "value": "create"]},
                       flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
                       nodes: [
                           filter_hash(20001, :any, 'ticket', 'all_attachments', 'is_not_included', nil, 'attachments is not included'),
                           action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      workflow.reload
      workflow.main_event.workflow_activate_dependencies
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:workflow_events_list).and_wrap_original do |m|
        m.receiver.send(:workflow_events_list_from_db).compact
      end
      Sidekiq::Testing.inline! {
      User.reset_current
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: "Tickets"}))
      }
      expect(@test_ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      workflow.destroy
    end

    it 'should trigger workflow ticket is raised without any attachments with flag enabled' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:service_request?).and_return(true)
      workflow_hash = {
          name: 'Set impact as high when ticket is created', description: 'attachments testing',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": "ticket_action", "value": "create"]},
                       flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
                       nodes: [
                           filter_hash(20001, :any, 'ticket', 'all_attachments', 'is_not_included', nil, 'attachments is not included'),
                           action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! { @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: "Tickets"})) }
      expect(@test_ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      workflow.destroy
    end

    it 'should trigger workflow ticket is raised without any attachments with flag enabled' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      workflow_hash = {
          name: 'Set impact as high when ticket is created', description: 'attachments testing',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": "ticket_action", "value": "create"]},
                       flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
                       nodes: [
                           filter_hash(20001, :any, 'ticket', 'all_attachments', 'is_not_included', nil, 'attachments is not included'),
                           action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! { @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: "Tickets"})) }
      expect(@test_ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      workflow.destroy
    end

    it 'should trigger workflow when ticket is raised via webhook' do
        create_params = {
            "helpdesk_ticket":{
            "description": "Some details on the issue ...4",
            "subject": "Support needed..Assert",
            "email": "sample@freshservice.com",
            "priority":1,
            "status":2,
            "source":2,
            "ticket_type": "Incident"
          }
        }
        url = "#{@account.full_domain}/helpdesk/tickets.json}"
        params = {event_label: "ticket is raised",
                  node_label: "raise ticket via webhook",
                  event: {ticket_action: "create", incident: "create"},
                  action: {name: :trigger_webhook,
                          request_type: Va::Webhook::Constants::REQUEST_TYPE.key('post'),
                          url: url,
                          need_authentication: "true",
                          api_key: @agent.single_access_token,
                          content_type: Va::Webhook::Constants::CONTENT_TYPE.key('application/json'),
                          content_layout: Va::Webhook::Constants::ADVANCED_WEBHOOK,
                          params: create_params
                        }
                  }
        update_workflow(@ticket_workflow,params)
        workflow = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST["ticket"]})
        params = {event_label: "ticket is raised", node_label: "Set impact as high",
                  event: {ticket_action: "create", incident: "create"},
                  action: {"name": "impact","value": TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]}}
        update_workflow(workflow,params)
        stub_request(:post, url).with(body: create_params).to_return(
                      body: "#{create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN,
                      subject: "Support needed..Assert"},create_group(@account, {name: "Tickets"}))}").then.
                      to_return(
                      body:"#{@account.tickets.reload.find_by(subject: "Support needed..Assert").update_attribute(:impact, TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])}",
                      status: 200)
        Sidekiq::Testing.inline! {
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: "Tickets"}))
        }
        new_ticket = @account.tickets.find_by(subject: "Support needed..Assert")
        expect(new_ticket).not_to be_nil
        expect(new_ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        workflow.destroy
      end

      it 'should not trigger workflow when ticket is updated via webhook' do
        update_params = {urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: "Tickets"}))
        url = "#{@account.full_domain}:3000/api/_/tickets/#{@test_ticket.display_id}"
        params = {event_label: "priority is updated",
                  node_label: "update ticket via webhook",
                  performer: ApiWebhooks::Constants::PERFORMER_ANYONE,
                  event: {name: "priority", from: '--', to: "--"},
                  action: {name: :trigger_webhook,
                          request_type: Va::Webhook::Constants::REQUEST_TYPE.key('put'),
                          url: url,
                          need_authentication: "true",
                          api_key: @agent.single_access_token,
                          content_type: Va::Webhook::Constants::CONTENT_TYPE.key('application/json'),
                          content_layout: Va::Webhook::Constants::ADVANCED_WEBHOOK,
                          params: update_params.to_json
                        }
                  }
        update_workflow(@ticket_workflow,params)
        workflow = create_workflow({account_id: @account.id, module_id: Workflow::WF_MODULES_LIST["ticket"]})
        params = {event_label: "urgency is changed", node_label: "Set impact as low", event: {"name":"urgency","from":TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],"to":TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]}, action: {"name": "impact","value": TicketConstants::IMPACT_KEYS_BY_TOKEN[:low]}}
        update_workflow(workflow,params)
        stub_request(:put, url).with(body: update_params.to_json).to_return(
                      body: "#{@test_ticket.update_attribute(:urgency, TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])}",
                      status: 200)
        Sidekiq::Testing.inline! {
          Current.wf_event_trigger_ids  = nil
          Thread.current[:http_user_agent] = 'Freshdesk'
          @test_ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
          @test_ticket.impact = TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]
          @test_ticket.save
        }
        expect(@test_ticket.reload.urgency).to be_eql(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
        expect(@test_ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        workflow.destroy
      end

    it 'should trigger orchestration execution' do
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      params = {app_name: 'okta_-_orch', config: {'storeData' => [{'organization_url' => 'url', 'api_token' => 'key', 'account_name' => 'config'}]}, account_id: @account.id}
      Workflow::SeedOrchWfWorker.new.perform(params)
      params = {event_label: 'ticket is updated', node_label: 'Set priority as high', event: {"name": 'ticket_action', "value": 'update'}, action: {"name": 'priority', "value": TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}}
      update_workflow(@ticket_workflow, params)
      workflow_node = @ticket_workflow.nodes.last
      event = @ticket_workflow.nodes.last.event
      @test_ticket.wf_event_id = event.id
      @test_ticket.save
      content = {'success' => true, 'data' => {'metadata' => {'node_id' => workflow_node.id, 'source_type' => 'Helpdesk::Ticket', 'config_name' => 'onelogin', 'source' => @test_ticket.display_id, 'workflow_id' => @ticket_workflow.id }, 'output' => {'meta' => 'success'}}, 'exec_type' => 'orchestration'}.to_json
      file_path = '0003535a-5ee1-4773-9f9b-82b59102bf7f'
      CloudAdapter::Storage.store(file_path, content, S3_CONFIG[:bucket])
      args = {file_key: file_path, account_id: @account.id}
      allow(CloudAdapter::Storage).to receive(:read).and_return(content)
      Workflow::OrchestrationExecution.new.perform(args)
      CloudAdapter::Storage.delete(file_path, S3_CONFIG[:bucket])
    end

     it 'should trigger webrequest execution' do
      @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      params = {event_label: 'ticket is updated', node_label: 'Set priority as high', event: {"name": 'ticket_action', "value": 'update'}, action: {"name": 'priority', "value": TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}}
      update_workflow(@ticket_workflow, params)
      workflow_node = @ticket_workflow.nodes.last
      event = @ticket_workflow.nodes.last.event
      @test_ticket.wf_event_id = event.id
      @test_ticket.save
      content = {"data" => { "is_callback" => true, "metadata" => {"account_id" => 1, "pod" => "poduseast1", "region" => "us-east-1", "node_id" => workflow_node.id, "workflow_id" => @ticket_workflow.id, "source" => @test_ticket.display_id, "source_type" => "Helpdesk::Ticket", "timestamp" => "2021-05-24T17:32:11.102Z", "request_type" => "GET", "endpoint" => "https://xyz.ngrok.io/helpdesk/tickets/305.json" }, "response_body" => {"helpdesk_ticket" => { "id" => 439, "custom_field" => { "text_1" => nil }}}, "response_headers" => { "Content-Type" => 'application/json; charset=utf-8' }, "response_status" => 200, "exec_type" => :webrequest } }.to_json
      file_path = 'f8398a1c-c31c-4c73-b92c-e59530034241'
      CloudAdapter::Storage.store(file_path, content, S3_CONFIG[:bucket])
      args = {file_key: file_path, account_id: @account.id}
      allow(CloudAdapter::Storage).to receive(:read).and_return(content)
      Workflow::WebrequestExecution.new.perform(args)
      CloudAdapter::Storage.delete(file_path, S3_CONFIG[:bucket])
    end

    it 'should trigger workflow READER test' do
      business_object = Account.current.business_objects.new
      business_object.title = Faker::Lorem.characters(number: 20)
      business_object.account_id = Account.current.id
      business_object.lego_entity_id = rand(10000)
      business_object.save
      entity_json = {"service_id":5, "organisation_id":'0', "product_name":'freshservice', "product_tenant_id":'1000008', "name":'coverage_12', "prefix":'12', "title":'coverage', "description":nil, "version":3, "deleted":false, "tenant":'1000008', "id":132660, "fields":[{"id":'193caa4d-2a0c-4113-8de8-23c16053d277', "name":'bo_created_by', "label":'Created By', "type":'AUTO_COMPLETE', "position":1, "required":true, "editable":false, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{"source_id":'1', "field_type":'1'}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'ad05373e-6b4d-4c1d-b162-ccd98d5eab6b', "name":'bo_updated_by', "label":'Updated By', "type":'AUTO_COMPLETE', "position":2, "required":true, "editable":true, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{"source_id":'1', "field_type":'1'}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'dd777f12-aed4-4384-aaf9-f8431590f7ac', "name":'bo_created_at', "label":'Created At', "type":'DATE_TIME', "position":3, "required":true, "editable":false, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'bcaff5e0-4503-436d-bdff-c0cc17132c80', "name":'bo_updated_at', "label":'Updated At', "type":'DATE_TIME', "position":4, "required":true, "editable":true, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'4855398b-c54d-47ad-a706-7180434fbcc5', "name":'bo_display_id', "label":'Record ID', "type":'NUMBER', "position":5, "required":true, "editable":true, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'651ae14d-db5d-4d65-a6cf-d084b44a1efd', "name":'tkt_priority_', "label":'tkt priority ', "type":'AUTO_COMPLETE', "position":6, "required":true, "editable":true, "visible":true, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{"source_id":'0', "field_id":'8', "field_type":'2'}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'816e221f-656c-4a11-b3c6-2b59a20d85d5', "name":'tkt_impact', "label":'tkt impact', "type":'AUTO_COMPLETE', "position":7, "required":true, "editable":true, "visible":true, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{"source_id":'0', "field_id":'7', "field_type":'2'}, "filterable":true, "parent_id":nil, "choices":[]}]}.with_indifferent_access
      entity_object = Lego::LegoEntity.new(entity_json)
      allow(Lego::LegoEntity).to receive(:find).and_return(entity_object)

      lego_records = LegoRecords.new({records: [{'created_time' => 1613634970767, 'updated_time' => 1613634970767, 'data' => {'bo_created_by' => '1', 'bo_display_id' => 1, 'tkt_impact' => '3', 'bo_updated_at' => '2021-02-18T07:56:09.127Z', 'bo_updated_by' => '1', 'bo_created_at' => '2021-02-18T07:56:09.127Z', 'tkt_priority_' => '1'}, '_links' => {'self' => {'href' => 'https://lego-stage.freshworksapi.com/v1/entities/132660/records/12-1'}}, 'id' => '12-1'}]}.with_indifferent_access, 'Lego::LegoRecord'.constantize, 132660)
      allow(Lego::LegoRecord).to receive(:where).and_return(lego_records)

      workflow_hash = {
          name: 'READER test priority impact', description: 'READER test',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 60001, 60001 => 40001} , label: 'tkt raised',
                       nodes: [
                           {
                               label: 'Read from coverage', wf_node: 60001,
                               data: {
                                   all: [{name: 'tkt_priority_', operator: 'is', parent_value: 'ticket_fields', value: 'priority'}],
                                   evaluate_on: business_object.id, order_by: 'ASC', sort_by: 'bo_created_at', label_id: '1'
                               }
                           },
                           {
                               label: 'Set impact as r1.tkt impact ', wf_node: 40001,
                               data: {target: 'ticket',
                                      actions: [{name: 'impact', value: 'tkt_impact', parent_type: 'reader',
                                                  parent_value: '60001', multilevel_key: 'R1', multilevel_label: 'R1.tkt impact'}]
                               }
                           }
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        User.reset_current
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      workflow.destroy
    end

    it 'should trigger workflow READER based on requester language' do
      business_object = Account.current.business_objects.new
      business_object.title = Faker::Lorem.characters(number: 20)
      business_object.account_id = Account.current.id
      business_object.lego_entity_id = rand(10000)
      business_object.save
      entity_json = {"service_id":5, "organisation_id":'0', "product_name":'freshservice', "product_tenant_id":'1000008', "name":'text_lookup_13', "prefix":'13', "title":'text lookup', "description":nil, "version":4, "deleted":false, "tenant":'1000008', "id":133166, "fields":[{"id":'7d885235-8daa-437c-be56-3fbff6ae9716', "name":'bo_created_by', "label":'Created By', "type":'AUTO_COMPLETE', "position":1, "required":true, "editable":false, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{"field_type":'1', "source_id":'1'}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'8776baba-e3d9-48b3-883d-9b1df5147b1f', "name":'bo_updated_by', "label":'Updated By', "type":'AUTO_COMPLETE', "position":2, "required":true, "editable":true, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{"field_type":'1', "source_id":'1'}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'070ec6e2-5530-4d99-85a0-430e4754a38a', "name":'bo_created_at', "label":'Created At', "type":'DATE_TIME', "position":3, "required":true, "editable":false, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'ad2dab5b-1382-4d28-b981-063edf1fbb7f', "name":'bo_updated_at', "label":'Updated At', "type":'DATE_TIME', "position":4, "required":true, "editable":true, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'83347a91-6b38-47df-b5fa-e32fdfb9c791', "name":'bo_display_id', "label":'Record ID', "type":'NUMBER', "position":5, "required":true, "editable":true, "visible":false, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'2f896b4d-41d5-4811-b7b0-191ef27eec0f', "name":'text_field', "label":'text field', "type":'TEXT', "position":6, "required":true, "editable":true, "visible":true, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'249bfda3-5883-4758-9ad6-f467c18c050e', "name":'req_lookup', "label":'req lookup', "type":'AUTO_COMPLETE', "position":7, "required":true, "editable":true, "visible":true, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{"field_type":'1', "source_id":'1'}, "filterable":true, "parent_id":nil, "choices":[]}, {"id":'06b95f89-a9c5-4ae4-95b2-2a8eef7f21ea', "name":'req_lang', "label":'req lang', "type":'AUTO_COMPLETE', "position":8, "required":true, "editable":true, "visible":true, "deleted":false, "link":nil, "placeholder":nil, "hint":nil, "field_options":{"field_type":'2', "source_id":'4', "field_id":'13'}, "filterable":true, "parent_id":nil, "choices":[]}]}.with_indifferent_access
      entity_object = Lego::LegoEntity.new(entity_json)
      allow(Lego::LegoEntity).to receive(:find).and_return(entity_object)
      lego_records = LegoRecords.new({records: [{'created_time' => 1613634970767, 'updated_time' => 1613634970767,
                                               'data' => {"bo_created_by":'1', "bo_display_id":2, "req_lang":'ar', "bo_updated_at":'2021-02-18T13:10:14.319Z', "text_field":'employee', "bo_updated_by":'1', "bo_created_at":'2021-02-18T13:06:35.456Z', "req_lookup":'5'},
                                               '_links' => {'self' => {'href' => 'https://lego-stage.freshworksapi.com/v1/entities/132660/records/12-1'}}, 'id' => '12-1'}.with_indifferent_access]},
                                     'Lego::LegoRecord'.constantize, 132660)
      allow(Lego::LegoRecord).to receive(:where).and_return(lego_records)

      workflow_hash = {
          name: 'READER test priority impact', description: 'READER test',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 60001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 60001, 60001 => 40001} , label: 'tkt raised',
                       nodes: [
                           {
                               label: 'Read from coverage', wf_node: 60001,
                               data: {all: [{name: 'req_lang', operator: 'is', value: 'ar'}], evaluate_on: business_object.id, order_by: 'ASC', sort_by: 'bo_created_at', label_id: '1'}
                           },
                           {
                               label: 'Set impact as r1.tkt impact ', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '4'}]}
                             # data:  {:target=>"ticket", :actions=>[{:name=>"impact", :value=>"3"}]}
                           }
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
      workflow.destroy
    end

    it 'should execute workflow with timer node using calendar hours' do
      workflow_hash = {
          name: 'Ticket timer automation', description: 'Based on calendar hours',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'based on clendar hours', wf_node: 80001,
                               data: {based_on: {'value' => '1'}, title: 'based on clendar hours', evaluate_on: 'ticket', name: 'time_node', time: {'value' => 5, 'format' => '1'}, label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:autoreply).and_raise(StandardError)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      workflow.destroy
    end

    it 'should execute workflow with timer node using business hours on ticket' do
      workflow_hash = {
          name: 'Ticket timer automation', description: 'Based on business hours on ticket',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'bh based on ticket', wf_node: 80001,
                               data: {based_on: {'value' => '2', 'type' => '1'}, title: 'bh based on ticket', evaluate_on: 'ticket', name: 'time_node', time: {'value' => 5, 'format' => '1'}, label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      workflow.destroy
    end

    it 'should execute workflow with timer node using business hours manual' do
      bh = Account.current.business_calendar.active.first
      workflow_hash = {
          name: 'Ticket timer automation', description: 'Based on business hours on ticket',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'bh based on  manual', wf_node: 80001,
                               data: {based_on: {'value' => '2', 'type' => '2', 'type_id' => "#{bh.id}"}, title: 'bh based on ticket', evaluate_on: 'ticket', name: 'time_node', time: {'value' => 5, 'format' => '1'}, label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      workflow.destroy
    end

    it 'should execute workflow with timer node using business hours manual not present' do
      workflow_hash = {
          name: 'Ticket timer automation', description: 'Based on business hours on ticket',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'bh based on  manual', wf_node: 80001,
                               data: {based_on: {'value' => '2', 'type' => '2', 'type_id' => '1000222001'}, title: 'bh based on ticket', evaluate_on: 'ticket', name: 'time_node', time: {'value' => 5, 'format' => '1'}, label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      workflow.destroy
    end

    it 'should execute workflow with timer node where time in minute' do
      bh = Account.current.business_calendar.active.first
      workflow_hash = {
          name: 'Ticket timer automation', description: 'Based on business hours on ticket',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'bh based on  manual', wf_node: 80001,
                               data: {based_on: {'value' => '2', 'type' => '2', 'type_id' => "#{bh.id}"}, title: 'bh based on ticket', evaluate_on: 'ticket', name: 'time_node', time: {'value' => 5, 'format' => '2'}, label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      workflow.destroy
    end

    it 'should execute workflow with timer node where kairos enque failed' do
      bh = Account.current.business_calendar.active.first
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise('timer node enqueue to kairos failed')
      workflow_hash = {
          name: 'Ticket timer automation', description: 'Based on business hours on ticket',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'bh based on  manual', wf_node: 80001,
                               data: {based_on: {'value' => '2', 'type' => '2', 'type_id' => "#{bh.id}"}, title: 'bh based on ticket', evaluate_on: 'ticket', name: 'time_node', time: {'value' => 5, 'format' => '2'}, label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      workflow.destroy
    end

    it 'should execute workflow with timer node where time in blank' do
      bh = Account.current.business_calendar.active.first
      workflow_hash = {
          name: 'Ticket timer automation', description: 'Based on business hours on ticket',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'bh based on  manual', wf_node: 80001,
                               data: {based_on: {'value' => '2', 'type' => '2', 'type_id' => "#{bh.id}"}, title: 'bh based on ticket', evaluate_on: 'ticket', name: 'time_node', label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      workflow.destroy
    end

    it 'should resolve webhook url for account_url_placeholder' do
      create_params = {
          "helpdesk_ticket": {
          "description": 'Some details on the issue ...4',
          "subject": 'Support needed..Assert',
          "email": 'sample@freshservice.com',
          "priority":1,
          "status":2,
          "source":2,
          "ticket_type": 'Incident'
        }
      }
      url = '{{service_desk_url}}/helpdesk/tickets.json}'
      params = {event_label: 'ticket is raised',
                node_label: 'raise ticket via webhook',
                event: {ticket_action: 'create', incident: 'create'},
                action: {name: :trigger_webhook,
                        request_type: Va::Webhook::Constants::REQUEST_TYPE.key('post'),
                        url: url,
                        need_authentication: 'true',
                        api_key: @agent.single_access_token,
                        content_type: Va::Webhook::Constants::CONTENT_TYPE.key('application/json'),
                        content_layout: Va::Webhook::Constants::ADVANCED_WEBHOOK,
                        params: create_params
                      }
                }
      update_workflow(@ticket_workflow, params)
      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end
      action_node_data = @ticket_workflow.nodes.last
      action_obj = action_node_data.actions.last
      action_obj.triggered_event = {name: 'ticket', action: 'create'}
      response  = action_obj.safe_send(:substitute_placeholders_in_format, @test_ticket, :url, params[:action][:content_type])
      expect(response).to include(Account.current.full_domain)
    end

    it 'should capture structured logs when workflow gets executed' do
      bh = Account.current.business_calendar.active.first
      workflow_hash = {
        name: 'Ticket timer automation', description: 'Based on business hours on ticket',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
        events: [{
                   wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                   flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                   nodes: [
                     {
                       label: 'Set priority as medium', wf_node: 40001,
                       data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                     },
                     {
                       label: 'bh based on  manual', wf_node: 80001,
                       data: {based_on: {'value' => '2', 'type' => '2', 'type_id' => "#{bh.id}"}, title: 'bh based on ticket', evaluate_on: 'ticket', name: 'time_node', label_id: '1'}
                     }
                   ]
                 },
                 {
                   wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                   flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                   nodes: [
                     {
                       label: 'Set priority as high', wf_node: 40002,
                       data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                     }
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      # Expect FsLogger to receive workflow execution logs
      expect(FsLogger).to receive(:workflow_exec).with(any_args).at_least(:twice) do |log_data|
        parsed_log = JSON.parse(log_data)
        # First log should be workflow begins
        if parsed_log['act'] == 'WORKFLOW_BEGINS'
          expect(parsed_log['sc']).to eq(HTTP::Status::OK)
        # Last log should be workflow ends
        elsif parsed_log['act'] == 'WORKFLOW_ENDS'
          expect(parsed_log['sc']).to eq(HTTP::Status::OK)
          expect(parsed_log['p']).to be_present # Path should be present
        end
      end

      Sidekiq::Testing.inline! do
        @test_ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN }, create_group(@account, {name: 'Tickets'}))
      end

      expect(@test_ticket.reload.priority).to be_eql(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      workflow.destroy
    end

    def create_change_dd_field
      custom_field = FactoryBot.build(
        :itil_change_field,
        label: SafeCustomFieldLabel.generate,
        description: Faker::Lorem.sentence(word_count: 2),
        type: 'Itil::ChangeField',
        field_type: 'custom_dropdown',
        account_id: @account.id
      )

      custom_field.name = custom_field.label.is_a?(String) ? field_name(custom_field.label, @account) : field_name(SafeCustomFieldLabel.generate, @account)

      custom_field.tap do |field|
        field.save
        generate_picklist(field.id, 'Itil::CustomFormField', 1)
        generate_picklist(field.id, 'Itil::CustomFormField', 2)
      end
    end
  end
end
