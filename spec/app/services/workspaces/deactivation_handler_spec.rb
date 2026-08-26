# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspaces::DeactivationHandler, type: :service, account_mode: :msp do
  include WorkspaceTestHelper

  describe '#call' do
    context 'when workspace is not found' do
      let(:workspace_id) { Faker::Number.number.to_i }

      it 'does not call deactivation services' do
        expect(Workspaces::UnlinkAnnouncementsService).not_to receive(:call)
        expect(Workspaces::UsersDeactivationHandler).not_to receive(:call)
        described_class.call(workspace_id: workspace_id)
      end
    end

    context 'when workspace is found' do
      let(:workspace) { create_workspace({}) }
      let(:workspace_id) { workspace.display_id }

      it 'calls deactivation services' do
        expect(Workspaces::UnlinkAnnouncementsService).to receive(:call).with(workspace: workspace)
        expect(Workspaces::UsersDeactivationHandler).to receive(:call).with(workspace: workspace)
        described_class.call(workspace_id: workspace_id)
      end
    end
  end
end
