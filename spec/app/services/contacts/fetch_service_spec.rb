# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Contacts::FetchService, type: :service do
  let(:global_workspace) { Account.current.global_workspace_from_cache }
  let(:primary_workspace) { Account.current.workspaces.primary_workspace }

  describe '#call' do
    context 'when account mode is ITSM' do
      context 'when the account is in single_workspace_mode' do
        before { allow(Workspace).to receive(:single_workspace_mode).and_return(true) }

        context 'when the workspace is global' do
          it 'returns all contacts in the account' do
            service = described_class.new(workspace_id: global_workspace.display_id)
            expect(service.call).to eq(Account.current.associated_users.contacts.visible.where(user_role: [nil, User::USER_TYPE_CODE[:system_user]]))
          end
        end

        context 'when the workspace is primary' do
          it 'returns all contacts in the account' do
            service = described_class.new(workspace_id: primary_workspace.display_id)
            expect(service.call).to eq(Account.current.associated_users.contacts.visible.where(user_role: [nil, User::USER_TYPE_CODE[:system_user]]))
          end
        end
      end

      context 'when the account is not in single_workspace_mode' do
        before { allow(Workspace).to receive(:single_workspace_mode).and_return(false) }

        context 'when the workspace is global' do
          it 'returns all contacts in the account' do
            service = described_class.new(workspace_id: global_workspace.display_id)
            expect(service.call).to eq(Account.current.associated_users.contacts.visible.where(user_role: [nil, User::USER_TYPE_CODE[:system_user]]))
          end
        end

        context 'when the workspace is non-global' do
          it 'returns all contacts in the account' do
            service = described_class.new(workspace_id: primary_workspace.display_id)
            expect(service.call).to eq(Account.current.associated_users.contacts.visible.where(user_role: [nil, User::USER_TYPE_CODE[:system_user]]))
          end
        end
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      context 'when the workspace is global' do
        it 'returns the contacts in the account' do
          service = described_class.new(workspace_id: global_workspace.display_id)
          expect(service.call).to eq(Account.current.associated_users.contacts.visible.where(user_role: [nil, User::USER_TYPE_CODE[:system_user]]))
        end
      end

      context 'when the workspace is non-global' do
        it 'returns the contacts in the workspace' do
          service = described_class.new(workspace_id: primary_workspace.display_id)
          expect(service.call.pluck(:email)).to match_array(primary_workspace.associated_users.contacts.visible.pluck(:email))
        end
      end
    end
  end
end
