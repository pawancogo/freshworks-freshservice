# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WorkspaceStrategies::Visible do
  include WorkspaceTestHelper

  shared_examples 'visibility check' do |module_type, workspace_type, expected_result|
    let(:global_workspace) { Account.current.global_workspace_from_cache }
    let(:local_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false) }
    let(:primary_workspace) { Workspace.primary_workspace }

    it "returns #{expected_result}" do
      obj = described_class.new(module_type: module_type, workspace: send(workspace_type))
      expect(obj.call).to eq(expected_result)
    end
  end

  describe '#call' do
    context 'when account is itsm' do
      context 'when the account is single_workspace_mode' do
        before(:each) do
          allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        end

        context 'when the module is global' do
          include_examples 'visibility check', :departments, :global_workspace, true
          include_examples 'visibility check', :departments, :primary_workspace, true
        end

        context 'when the module is local' do
          include_examples 'visibility check', :groups, :primary_workspace, true
          include_examples 'visibility check', :groups, :global_workspace, false
        end

        context 'when the module is global and local' do
          include_examples 'visibility check', :email_settings_and_mailboxes, :global_workspace, false
          include_examples 'visibility check', :email_settings_and_mailboxes, :primary_workspace, true
        end
      end

      context 'when the account is not a single_workspace_mode' do
        before(:each) do
          allow(Workspace).to receive(:single_workspace_mode).and_return(false)
        end

        context 'when the module is global' do
          include_examples 'visibility check', :departments, :global_workspace, true
          include_examples 'visibility check', :departments, :local_workspace, false
        end

        context 'when the module is local' do
          include_examples 'visibility check', :groups, :local_workspace, true
          include_examples 'visibility check', :groups, :global_workspace, false
        end

        context 'when the module is global and local' do
          include_examples 'visibility check', :email_settings_and_mailboxes, :global_workspace, false
          include_examples 'visibility check', :email_settings_and_mailboxes, :primary_workspace, true
          include_examples 'visibility check', :email_settings_and_mailboxes, :local_workspace, true
        end
      end
    end

    context 'when account is msp', account_mode: :msp do
      context 'when the module is global' do
        include_examples 'visibility check', :closure_rules, :global_workspace, true
        include_examples 'visibility check', :closure_rules, :local_workspace, false
      end

      context 'when the module is local' do
        include_examples 'visibility check', :departments, :local_workspace, true
        include_examples 'visibility check', :departments, :global_workspace, false
      end

      context 'when the module is global and local' do
        include_examples 'visibility check', :email_settings_and_mailboxes, :global_workspace, true
        include_examples 'visibility check', :email_settings_and_mailboxes, :local_workspace, true
      end
    end
  end
end
