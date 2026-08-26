# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::EmailNotification do
  let(:account) { @account }
  let(:user) { @user }
  let(:workspace) { @account.workspaces.first }

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe '#itsm_list_tab_items', account_mode: :itsm do
    context 'when user is a business agent' do
      before do
        allow(user).to receive(:business_agent?).and_return(true)
      end

      it 'returns business agent items with fr_project in global workspace' do
        allow(workspace).to receive(:global_workspace?).and_return(true)
        allow(account).to receive(:features_included?).with(:fr_project).and_return(true)
        tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
        expect(tabs).to eq(%w[Tickets Tasks fr_project])
      end

      it 'returns only basic business agent items in non-global workspace' do
        allow(workspace).to receive(:global_workspace?).and_return(false)
        tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
        expect(tabs).to eq(%w[Tickets Tasks])
      end
    end

    context 'when user is not a business agent' do
      before do
        allow(user).to receive(:business_agent?).and_return(false)
      end

      context 'multi workspace mode in global workspace' do
        before do
          allow(::Workspace).to receive(:multi_workspace_mode?).and_return(true)
          allow(workspace).to receive(:global_workspace?).and_return(true)
        end

        it 'should return items for applicable features' do
          allow(account).to receive(:features_included?).with(:project).and_return(true)
          allow(account).to receive(:features_included?).with(:fr_project).and_return(true)
          allow(account).to receive(:features_included?).with(:journeys).and_return(true)
          expect(account).to receive(:mode).and_return('itsm')
          tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
          expect(tabs).to include('Tickets', 'Projects', 'fr_project')
        end

        it 'should not return items for applicable features' do
          allow(account).to receive(:features_included?).with(:project).and_return(false)
          allow(account).to receive(:features_included?).with(:fr_project).and_return(false)
          allow(account).to receive(:features_included?).with(:journeys).and_return(true)
          expect(account).to receive(:mode).and_return('itsm')
          tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
          expect(tabs).not_to include('Projects')
          expect(tabs).not_to include('fr_project')
        end
      end

      context 'multi workspace mode in non-global workspace' do
        before do
          allow(::Workspace).to receive(:multi_workspace_mode?).and_return(true)
          allow(workspace).to receive(:global_workspace?).and_return(false)
        end

        it 'returns all available items applicable' do
          allow(workspace).to receive(:itil_enabled?).and_return(true)
          allow(account).to receive(:features_included?).with(:cmdb).and_return(true)
          allow(account).to receive(:features_included?).with(:contract).and_return(true)
          allow(account).to receive(:features_included?).with(:purchase_order).and_return(true)
          allow(workspace).to receive(:features_included?).with(:oncall_scheduling).and_return(true)
          allow(workspace).to receive(:features_included?).with(:status_page).and_return(true)
          tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
          expect(tabs).to include(
                            'Tickets', 'Problems', 'Changes', 'Releases', 'CMDB', 'Contracts',
                            'Tasks', 'Purchase_Order', 'oncall_scheduling', 'status_page'
                          )
        end

        it 'should not returns all items applicable' do
          allow(workspace).to receive(:itil_enabled?).and_return(false)
          allow(account).to receive(:features_included?).and_return(false)
          allow(workspace).to receive(:features_included?).and_return(false)
          tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
          expect(tabs).not_to include('CMDB')
          expect(tabs).not_to include('contract')
          expect(tabs).not_to include('Problems')
          expect(tabs).not_to include('Contracts')
          expect(tabs).not_to include('Purchase_Order')
          expect(tabs).not_to include('oncall_scheduling')
          expect(tabs).not_to include('status_page')
        end
      end

      context 'in single workspace mode' do
        before do
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
        end

        it 'returns all available items when all features are present' do
          allow(workspace).to receive(:itil_enabled?).and_return(true)
          allow(account).to receive(:features_included?).with(:cmdb).and_return(true)
          allow(account).to receive(:features_included?).with(:contract).and_return(true)
          allow(account).to receive(:features_included?).with(:project).and_return(true)
          allow(account).to receive(:features_included?).with(:purchase_order).and_return(true)
          allow(account).to receive(:features_included?).with(:fr_project).and_return(true)
          allow(account).to receive(:features_included?).with(:oncall_scheduling).and_return(true)
          allow(account).to receive(:features_included?).with(:journeys).and_return(true)
          allow(account).to receive(:features_included?).with(:status_page).and_return(true)
          tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
          expect(tabs).to include(
                            'Tickets', 'Problems', 'Changes', 'Releases', 'CMDB', 'Contracts',
                            'Projects', 'Tasks', 'Purchase_Order', 'fr_project', 'oncall_scheduling',
                            'status_page'
                          )
        end

        it 'returns only basic items when no features are available' do
          allow(workspace).to receive(:itil_enabled?).and_return(true)
          allow(account).to receive(:features_included?).and_return(false)
          tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
          expect(tabs).to include('Tickets', 'Tasks')
        end
      end
    end
  end

  describe '#msp_list_tab_items', account_mode: :msp do

    it 'returns all MSP items including Tasks in global workspace' do
      allow(workspace).to receive(:global_workspace?).and_return(true)
      tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
      expect(tabs).to eq(%w[Users Tickets Tasks])
    end

    it 'returns basic MSP items without Tasks in non-global workspace' do
      allow(workspace).to receive(:global_workspace?).and_return(false)
      tabs = WorkspaceStrategies::Helpers::EmailNotification.fetch('list_tab_items')
      expect(tabs).to eq(%w[Users Tickets])
    end
  end
end
