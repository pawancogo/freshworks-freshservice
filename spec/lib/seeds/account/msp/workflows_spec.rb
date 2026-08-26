# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Account::Msp::Workflows, type: :model do
  let(:msp_account_workflow) { described_class.new }

  before { @agent.make_current }
  describe '#seed', account_mode: :msp do
    context 'when service catalog feature is not present' do
      before do
        Account.current.features.service_catalog.destroy
      end

      it '#should seed default workspace for msp account' do
        @account.all_workflows.destroy_all
        expect(@account.all_workflows.size).to eq(0)
        add_agent(@account).make_current
        expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
        msp_account_workflow.seed
        @account.reload
        expect(@account.all_workflows.size).to eq(4)
      end
    end

    context 'when service catalog feature is present' do
      it '#should seed default workspace for msp account' do
        @account.all_workflows.destroy_all
        expect(@account.all_workflows.size).to eq(0)
        add_agent(@account).make_current
        expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
        msp_account_workflow.seed
        @account.reload
        expect(@account.all_workflows.size).to eq(6)
      end
    end

    it '#should not seed default workflows if workflow is not enabled' do
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(false)
      expect(msp_account_workflow).not_to receive(:seed_workflows)
      msp_account_workflow.seed
    end

    it '#should not create workflow' do
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:er_wf_act_dct?).and_return(true)
      expect(msp_account_workflow).to receive(:workflows).and_return([{
        name: 'dummy_workflow',
        events: []
      }])
      expect(msp_account_workflow).not_to receive(:create_event)
      msp_account_workflow.seed
    end

    it '#should not create workflow if the workflow already exists' do
      @account.all_workflows.destroy_all
      expect(@account.all_workflows.size).to eq(0)
      add_agent(@account).make_current
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      msp_account_workflow.seed
      @account.reload
      expect(@account.all_workflows.size).to eq(6)
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      msp_account_workflow.seed
      @account.reload
      expect(@account.all_workflows.size).to eq(6)
    end

    it '#should create workflow with deactivate state' do
      @account.all_workflows.destroy_all
      expect(@account.all_workflows.size).to eq(0)
      allow_any_instance_of(Account).to receive(:er_wf_act_dct?).and_return(true)
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      allow_any_instance_of(Workflow::WfBase).to receive(:main_event).and_return(nil)
      expect(msp_account_workflow).to receive(:workflows).and_return([{ name: "Notify Agent about Child Ticket Updates", description: "When a child ticket is added to a parent ticket, the agent taking care of the parent ticket will be added as a watcher",
              status: ::Workflow::STATES[:inactive], position: 2, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 40001 => {c: "2", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "3"}, events: [{name: "child_ticket_added"}, {name: "responder_id", from: "--", to: "--"}]},
                  flow: {1 => 40001},
                  label: "When a child ticket is added",
                  nodes: [
                    { wf_node: 40001,
                      data: {target: "associated_child_tickets", actions: [{name: "add_watcher", value: "0"}]},
                      label: "Add assigned agent as Watcher"
                    }
                  ]
                }
              ]
            },
          { name: "Assign Ticket to the First Responder", description: "When an agent replies to, or adds a note to an unassigned ticket, it gets assigned to him/her automatically",
              status: ::Workflow::STATES[:active], position: 3, module_id: 1, additional_config: {1 => {c: "1", r: "1"}, 20001 => {c: "2", r: "1"}, 40001 => {c: "3", r: "1"}},
              events: [
                { wf_node: 1,
                  data: {performer: {"type" => "1"}, events: [{name: "reply_sent"}, {name: "note_type", value: "public"}]},
                  flow: {1 => 20001, 20001 => {1 => 40001}},
                  label: "Reply or Public note is added by agent",
                  nodes: [
                    { wf_node: 20001,
                      data: {any: [{evaluate_on: "ticket", name: "responder_id", operator: "is", value: ""}]},
                      label: "If no agent is assigned"
                    },
                    { wf_node: 40001,
                      data: {target: "ticket", actions: [{name: "responder_id", value: "-2"}]},
                      label: "Assign to event performing agent"
                    }
                  ]
                }
              ]
            }])
      msp_account_workflow.seed
      @account.reload
      expect(@account.all_workflows.size).to eq(2)
    end

    it '#get_send_approval returns data without modification when er_wf_approval_group_ui_migration is disabled' do
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(false)

      data = { name: 'send_approval_mail', value: '-3' }
      result = msp_account_workflow.send(:get_send_approval, data, :const_value)

      expect(result).to eq(data)
      expect(result[:group_name]).to be_nil
      expect(result[:approval_type]).to be_nil
    end

    it '#get_send_approval transforms data when er_wf_approval_group_ui_migration is enabled' do
      allow_any_instance_of(Account).to receive(:er_wf_approval_group_ui_migration?).and_return(true)

      data = { name: 'send_approval_mail', value: '-3' }
      result = msp_account_workflow.send(:get_send_approval, data, :const_value)

      expect(result[:group_name]).to eq('Group 1')
      expect(result[:approval_type]).to eq(1)
      expect(result[:default_template]).to eq(0)
      expect(result[:value]).to eq([{ type: 'const_users', value: -3 }])
    end
  end
end
