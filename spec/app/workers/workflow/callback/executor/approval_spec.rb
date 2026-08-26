# frozen_string_literal: true

require 'spec_helper'
require 'securerandom'

RSpec.describe Workflow::Callback::Executor::Approval do
  include TicketHelper
  include WorkflowsHelper
  include UsersHelper

  before_all do
    ActsAsTenant.current_tenant = @account
  end

  context 'Workflow should resume' do
    def create_workflow
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', Account.current.users.first.id.to_s)
                   ]
                 },
                 {
                   wf_node: 2,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 2 => { 1 => 40002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
    end

    it 'WorkflowEvent not found' do
      @account.all_workflows.where(module_id: 1).destroy_all
      args = {
        acts_as_tenant: true,
        user_id: 1,
        account_id: Account.current.id,
        mod_type: 'Helpdesk::Ticket',
        entity_id: 1,
        wf_event_id: -1,
        wf_jid: SecureRandom.hex,
        approval_sets_resumption_status: 1,
        hidden_event_approval_set_ids: [1, 2]
      }
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      expect { Workflow::Callback::Executor::Approval.new(args).resume_execution }.to raise_error
    end

    it 'succeeds' do
      @account.all_workflows.where(module_id: 1).destroy_all
      user = add_test_agent(@account).make_current
      wf = create_workflow
      ticket = create_ticket
      args = {
        acts_as_tenant: true,
        user_id: user.id,
        account_id: Account.current.id,
        mod_type: 'Helpdesk::Ticket',
        entity_id: ticket.id,
        wf_event_id: wf.events.find_by(wf_node: 2).id,
        wf_jid: SecureRandom.hex,
        approval_sets_resumption_status: 1,
        hidden_event_approval_set_ids: [1, 2]
      }
      job_id = SecureRandom.uuid
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(job_id)
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
      mocked_response = { success: true }
      allow_any_instance_of(ApprovalSets::V2::Private::Client).to receive(:bulk_update_approvals_set).and_return(mocked_response)
      Workflow::Callback::Executor::Approval.new(args).resume_execution
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    end

    it 'is global true' do
      @account.all_workflows.where(module_id: 1).destroy_all
      user = add_test_agent(@account).make_current
      wf = create_workflow
      ticket = create_ticket
      args = {
        acts_as_tenant: true,
        user_id: user.id,
        account_id: Account.current.id,
        mod_type: 'Helpdesk::Ticket',
        entity_id: ticket.id,
        wf_event_id: wf.events.find_by(wf_node: 2).id,
        wf_jid: SecureRandom.hex,
        approval_sets_resumption_status: 1,
        hidden_event_approval_set_ids: [1, 2]
      }
      job_id = SecureRandom.uuid
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(job_id)
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow_any_instance_of(Account).to receive(:wf_seamless_exe?).and_return(true)
      allow_any_instance_of(Workflow::WfBase).to receive(:workspace_id).and_return(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      allow_any_instance_of(Workflow::Callback::Executor::Approval).to receive(:delete_node_context).and_return(true)
      allow_any_instance_of(Workflow::Callback::Executor::Approval).to receive(:system_changes_present?).and_return(false)
      allow_any_instance_of(ActiveModel::Errors).to receive(:any?).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
      mocked_response = { success: true }
      allow_any_instance_of(ApprovalSets::V2::Private::Client).to receive(:bulk_update_approvals_set).and_return(mocked_response)
      Workflow::Callback::Executor::Approval.new(args).resume_execution
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    end

    it 'execution error' do
      @account.all_workflows.where(module_id: 1).destroy_all
      user = add_test_agent(@account).make_current
      wf = create_workflow
      ticket = create_ticket
      args = {
        acts_as_tenant: true,
        user_id: user.id,
        account_id: Account.current.id,
        mod_type: 'Helpdesk::Ticket',
        entity_id: ticket.id,
        wf_event_id: wf.events.find_by(wf_node: 2).id,
        wf_jid: SecureRandom.hex,
        approval_sets_resumption_status: 1,
        hidden_event_approval_set_ids: [1, 2]
      }
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:save).and_raise(StandardError, 'Test save error')
      expect { Workflow::Callback::Executor::Approval.new(args).resume_execution }.to raise_error
    end

    it 'workflow should not be triggered' do
      @account.all_workflows.where(module_id: 1).destroy_all
      user = add_test_agent(@account).make_current
      wf = create_workflow
      ticket = create_ticket
      args = {
        acts_as_tenant: true,
        user_id: user.id,
        account_id: Account.current.id,
        mod_type: 'Helpdesk::Ticket',
        entity_id: ticket.id,
        wf_event_id: wf.events.find_by(wf_node: 2).id,
        wf_jid: SecureRandom.hex,
        approval_sets_resumption_status: 1,
        hidden_event_approval_set_ids: [1, 2]
      }
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:load_context_data).and_return(true)
      allow_any_instance_of(Workflow::Callback::Executor::Approval).to receive(:can_trigger_workflows?).and_return(false)
      mocked_response = { success: true }
      allow_any_instance_of(ApprovalSets::V2::Private::Client).to receive(:bulk_update_approvals_set).and_return(mocked_response)
      expect_any_instance_of(Helpdesk::Ticket).not_to receive(:save)
      Workflow::Callback::Executor::Approval.new(args).resume_execution
    end
  end
end
