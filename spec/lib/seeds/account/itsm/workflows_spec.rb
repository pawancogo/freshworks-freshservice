# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Account::Itsm::Workflows, type: :model do
  let(:itsm_account_workflow) { described_class.new }

  describe '#seed', account_mode: :itsm do
    it '#should seed default workspace for itsm account' do
      @account.all_workflows.destroy_all
      expect(@account.all_workflows.size).to eq(0)
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      itsm_account_workflow.seed
      @account.reload
      expect(@account.all_workflows.size).to eq(21)
    end

    it '#should not seed default workflows if workflow is not enabled' do
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(false)
      expect(itsm_account_workflow).not_to receive(:seed_workflows)
      itsm_account_workflow.seed
    end

    it '#should not create workflow' do
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      expect(itsm_account_workflow).to receive(:workflows).and_return([{
        name: 'dummy_workflow',
        events: []
      }])
      expect(itsm_account_workflow).not_to receive(:create_event)
      itsm_account_workflow.seed
    end

    it '#should set send_approval_mail action value as nil' do
      @account.all_workflows.destroy_all
      allow_any_instance_of(Workflow::WfBase).to receive(:main_event).and_return(nil)
      expect_any_instance_of(Account).to receive_message_chain(:cabs, :find_by).and_return(nil)
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      itsm_account_workflow.seed
      @account.reload
      expect(@account.all_workflows.where(name: 'CAB Approval for Major change requests')[0].events[0].nodes[1].data[:actions][0][:value]).to eq({'' => ['']})
    end

    it '#should set evaluate on bo_id for read from service item approvals' do
      dummy_bo = Account.current.business_objects.new.tap do |business_object|
        business_object.lego_entity_id = Faker::Number.number(digits: 3).to_i
        business_object.title = 'dummy_bo'
        business_object.save
      end
      expect_any_instance_of(Account).to receive_message_chain(:business_objects, :find_by).and_return(dummy_bo)
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      itsm_account_workflow.seed
      @account.reload
      expect(@account.all_workflows.where(name: 'Service Item Approval/Routing with Custom Objects')[0].events[0].nodes.find { |node| node.label == 'Read from service item approvals' }.data[:evaluate_on]).to eq(dummy_bo.id)
    end

    it '#should not seed Send Approval mail to Owners of Impacted Services workflow when item_powered_from_device42 is workflow_enabled' do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      @account.all_workflows.destroy_all
      allow_any_instance_of(Workflow::WfBase).to receive(:main_event).and_return(nil)
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      itsm_account_workflow.seed
      @account.reload
      expect(@account.all_workflows.find_by(name: 'Send Approval mail to Owners of Impacted Services')).to be_nil
    end
  end
end
