# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Workspace::PriorityMatrix, type: :model do
  include WorkspaceHelper

  let(:workspace) { create_workspaces }

  before do
    workspace.make_current
  end

  describe '.call' do
    it 'calls the seed method of subclass' do
      expect_any_instance_of(described_class).to receive(:seed).once
      described_class.call
    end
  end

  describe '#seed' do
    context 'when no priority matrix exists for workspace' do
      before do
        # Ensure no existing priority matrix for this workspace
        PriorityMatrix.where(workspace_id: workspace.display_id).delete_all
      end

      it 'creates a new priority matrix entry' do
        expect { described_class.call }.to change { PriorityMatrix.count }.by(1)
      end

      it 'creates priority matrix with correct attributes' do
        described_class.call

        priority_matrix = PriorityMatrix.find_by(workspace_id: workspace.display_id)
        expect(priority_matrix).to be_present
        expect(priority_matrix.workspace_id).to eq(workspace.display_id)
        expect(priority_matrix.account_id).to eq(@account.id)
        expect(priority_matrix.enabled).to be true
        expect(priority_matrix.impact_switch).to be false
        expect(priority_matrix.priority_values).to eq(::TicketConstants::URGENCY_IMPACT_VALUES)
      end
    end
  end
end
