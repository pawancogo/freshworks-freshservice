# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Workspace::Itsm::Workflows, type: :model do
  include WorkspaceTestHelper

  let(:itsm_workspace_workflow) { described_class.new }

  describe '#seed', account_mode: :itsm do
    before(:each) do
      expect_any_instance_of(Account).to receive(:workflow_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:workflow_orchestration?).and_return(true)
    end

    it '#should seed default workflows for it workspace' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :it, workspace_id: workspace.display_id }
      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(25)
    end

    it '#should not seed Send Approval mail to Owners of Impacted Services workflow for it workspace when item_powered_from_device42 is workflow_enabled', focus: true do
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :it, workspace_id: workspace.display_id }
      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.find_by(name: 'Send Approval mail to Owners of Impacted Services')).to be_nil
    end

    it '#should seed default workflows for hr workspace' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:hr])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :hr, workspace_id: workspace.display_id }
      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(10)
    end

    it '#should seed default workflows for facilities workspace' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:facilities])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :facilities, workspace_id: workspace.display_id }
      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(10)
    end

    it '#should seed default workflows for finance workspace' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:finance])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :finance, workspace_id: workspace.display_id }
      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(10)
    end

    it '#should seed default workflows for legal workspace' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:legal])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :legal, workspace_id: workspace.display_id }
      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(10)
    end

    it '#should seed default workflows for all_purpose workspace' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:all_purpose])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :all_purpose, workspace_id: workspace.display_id }
      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(10)
    end

    it '#should seed default workflows for blank_template workspace' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:blank_template])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :blank_template, workspace_id: workspace.display_id }
      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(0)
    end

    it '#should handle errors when workflow is not created and continue' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :it, workspace_id: workspace.display_id }

      # Raise error in create_workflow (w is nil) - covers w&.destroy! when w is nil
      call_count = 0
      allow(itsm_workspace_workflow).to receive(:create_workflow).and_wrap_original do |method, *args|
        call_count += 1
        raise StandardError, 'Workflow creation failed' if call_count == 1

        method.call(*args)
      end

      expect(Rails.logger).to receive(:error).with(/Error seeding the workflow fixtures/).at_least(:once)
      expect(Rails.logger).to receive(:tagged).with('ESM-FIXTURE').at_least(:once).and_yield

      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(24)
    end

    it '#should handle errors when workflow exists and destroy it' do
      workspace = create_workspace(primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
      workspace.make_current
      RequestStore.store[:workspace_creation_seeding] = { template_type: :it, workspace_id: workspace.display_id }

      # Raise error in create_event (after workflow created) - covers w&.destroy! when w exists
      call_count = 0
      allow(itsm_workspace_workflow).to receive(:create_event).and_wrap_original do |method, *args|
        call_count += 1
        raise StandardError, 'Event creation failed' if call_count == 1

        method.call(*args)
      end

      expect(Rails.logger).to receive(:error).with(/Error seeding the workflow fixtures/).at_least(:once)
      expect(Rails.logger).to receive(:tagged).with('ESM-FIXTURE').at_least(:once).and_yield

      itsm_workspace_workflow.seed
      workspace.reload
      expect(workspace.workflows.size).to eq(24)
    end
  end
end
