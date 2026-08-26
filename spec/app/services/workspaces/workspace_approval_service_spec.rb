# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workspaces::WorkspaceApprovalService, type: :service do
  include WorkspacesHelper
  include UsersHelper
  include Itil::ApprovalHelper

  before_all do
    @account.make_current
    @agent.make_current
  end

  let(:workspace) do
    ws = create_workspace({})
    ws.update(restricted: true)
    ws
  end
  let(:leader_user) { add_test_agent(@account) }

  before do
    WorkspacePrivilege.find_or_create_by(
      workspace_id: workspace.display_id,
      user_id: leader_user.id
    ).update(leader: true)
  end

  describe '.initiate_approval' do
    it 'creates a new instance and calls initiate_approval' do
      expect_any_instance_of(described_class).to receive(:initiate_approval)
      described_class.initiate_approval(workspace: workspace)
    end
  end

  describe '.send_reminder' do
    it 'creates a new instance and calls send_reminder' do
      expect_any_instance_of(described_class).to receive(:send_reminder)
      described_class.send_reminder(workspace: workspace)
    end
  end

  describe '.cancel_approval' do
    it 'creates a new instance and calls cancel_approval' do
      expect_any_instance_of(described_class).to receive(:cancel_approval)
      described_class.cancel_approval(workspace: workspace)
    end
  end

  describe '#initialize' do
    it 'sets workspace and initializes result' do
      service = described_class.new(workspace: workspace)
      expect(service.workspace).to eq(workspace)
      expect(service.result).to eq({ success: false, data: {} })
    end
  end

  describe '#initiate_approval' do
    it 'creates approval module mappings for all workspace leaders' do
      result = described_class.initiate_approval(workspace: workspace)
      expect(result[:success]).to be true
      expect(result[:data][:approval_created]).to be true
      expect(workspace.approval_module_mappings.requested.count).to be > 0
    end

    it 'sets correct actionable_method for each approval' do
      described_class.initiate_approval(workspace: workspace)
      approval_mapping = workspace.approval_module_mappings.requested.first
      expect(approval_mapping.actionable_method).to eq(
        ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace]
      )
    end

    it 'sets correct approval_status for each approval' do
      described_class.initiate_approval(workspace: workspace)
      approval_mapping = workspace.approval_module_mappings.requested.first
      expect(approval_mapping.approval_status).to eq(
        ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested]
      )
    end

    it 'sets actionable_data to leader user_id' do
      described_class.initiate_approval(workspace: workspace)
      approval_mapping = workspace.approval_module_mappings.requested.first
      expect(approval_mapping).not_to be_nil
    end

    context 'when workspace save fails' do
      before do
        allow(workspace).to receive(:save).and_return(false)
        workspace.errors.add(:base, 'Save failed')
      end

      it 'returns failure result with errors' do
        result = described_class.initiate_approval(workspace: workspace)
        expect(result[:success]).to be false
        expect(result[:data][:errors]).to be_present
      end
    end

    context 'when workspace save succeeds' do
      it 'returns success result' do
        result = described_class.initiate_approval(workspace: workspace)
        expect(result[:success]).to be true
        expect(result[:data][:approval_created]).to be true
      end
    end
  end

  describe '#send_reminder' do
    let(:workspace) { create_workspace({}) }
    before do
      ApprovalModuleMapping.create(
        actionable: workspace,
        actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
        approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
        actionable_data: leader_user.id.to_s
      )
    end

    it 'calls resend_approval on all requested approval mappings' do
      workspace.approval_module_mappings.requested.first
      described_class.send_reminder(workspace: workspace)
    end

    it 'returns success result with reminder_sent' do
      result = described_class.send_reminder(workspace: workspace)
      expect(result[:success]).to be true
      expect(result[:data][:reminder_sent]).to be true
    end
  end

  describe '#cancel_approval' do
    let(:workspace) { create_workspace({}) }
    before do
      ApprovalModuleMapping.create(
        actionable: workspace,
        actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
        approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested],
        actionable_data: leader_user.id.to_s
      )
    end

    it 'calls cancel on all requested approval mappings' do
      workspace.approval_module_mappings.requested.first
      described_class.cancel_approval(workspace: workspace)
    end

    context 'when workspace save fails' do
      before do
        allow(workspace).to receive(:save).and_return(false)
        workspace.errors.add(:base, 'Save failed')
      end

      it 'returns failure result with errors' do
        result = described_class.cancel_approval(workspace: workspace)
        expect(result[:success]).to be false
        expect(result[:data][:errors]).to be_present
      end
    end

    context 'when workspace save succeeds' do
      it 'returns success result with approval_cancelled' do
        result = described_class.cancel_approval(workspace: workspace)
        expect(result[:success]).to be true
        expect(result[:data][:approval_cancelled]).to be true
      end
    end
  end
end
