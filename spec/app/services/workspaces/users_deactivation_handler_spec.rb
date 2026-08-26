# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspaces::UsersDeactivationHandler, type: :service, account_mode: :msp do
  include WorkspaceTestHelper

  describe '#call' do
    context 'when workspace is not present' do
      it 'does not call deactivation services' do
        expect_any_instance_of(User).not_to receive(:deactivate_contact!)
        expect_any_instance_of(User).not_to receive(:deactivate_agent!)
        described_class.call(workspace: nil)
      end
    end

    context 'when workspace is present' do
      let(:workspace) { create_workspace({}) }

      context 'when workspace has no users' do
        it 'does not call deactivation services' do
          expect_any_instance_of(User).not_to receive(:deactivate_contact!)
          expect_any_instance_of(User).not_to receive(:deactivate_agent!)
          described_class.call(workspace: workspace)
        end
      end

      context 'when workspace has users' do
        let!(:user) { add_new_user(@account, { workspace_id: workspace.display_id }) }

        it 'calls both deactivation services' do
          expect_any_instance_of(User).to receive(:deactivate_contact!)
          expect_any_instance_of(User).to receive(:deactivate_agent!)
          described_class.call(workspace: workspace)
        end
      end
    end
  end
end
