# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WorkspaceStrategies::Helpers::AccountCommonMethods do
  let(:account_common_methods_helper) { Class.new { extend WorkspaceStrategies::Helpers::AccountCommonMethods } }

  describe 'allowed_keys' do
    it 'returns the allowed keys' do
      expect(account_common_methods_helper.send(:allowed_keys)).to eq(%i[default_friendly_email full_domain service_desk_name])
    end
  end

  describe 'itsm_default_friendly_email' do
    it 'returns the default friendly email of the current account' do
      expect(account_common_methods_helper.send(:itsm_default_friendly_email)).to eq(Account.current.default_friendly_email)
    end
  end

  describe 'msp_default_friendly_email' do
    before do
      @user = Account.current.users.first.make_current
      @user.workspace_users.destroy_all
    end

    it 'returns the default friendly email of the first member workspace of the current user when client is mapped' do
      @user.workspace_users.create(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      expect(account_common_methods_helper.send(:msp_default_friendly_email)).to eq(Workspace.primary_workspace.default_friendly_email)
    end

    it 'returns nil when no client is mapped' do
      expect(account_common_methods_helper.send(:msp_default_friendly_email)).to eq(nil)
    end
  end

  describe '#msp_full_domain', account_mode: :msp do
    let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }

    before do
      @user = User.first.make_current
      portal = instance_double('Portal', host: Account.current.full_domain)
      workspace = instance_double('Workspace', portal: portal)
      allow(@user).to receive_message_chain(:member_workspaces, :first).and_return(workspace)
    end

    it 'returns the portal URL of the first member workspace of the current user' do
      expect(account_common_methods_helper.send(:msp_full_domain)).to eq(Account.current.full_domain)
    end

    it 'returns nil when no portal is mapped' do
      allow(@user).to receive_message_chain(:member_workspaces, :first).and_return(instance_double('Workspace', portal: nil))
      expect(account_common_methods_helper.send(:msp_full_domain)).to be_nil
    end

    it 'returns nil when user has no member workspaces' do
      allow(@user).to receive_message_chain(:member_workspaces, :first).and_return(nil)
      expect(account_common_methods_helper.send(:msp_full_domain)).to be_nil
    end
  end

  describe 'itsm_full_domain' do
    it 'returns the full domain of the current account' do
      expect(account_common_methods_helper.send(:itsm_full_domain)).to eq(Account.current.full_domain)
    end
  end

  describe 'itsm_service_desk_name' do
    it 'returns the portal name when a portal is provided' do
      portal = double('Portal', name: 'Portal Name')
      expect(account_common_methods_helper.send(:itsm_service_desk_name, portal)).to eq('Portal Name')
    end

    it 'falls back to Account.current.portal_name when portal is nil' do
      allow_any_instance_of(Account).to receive(:portal_name).and_return('Account Portal Name')
      expect(account_common_methods_helper.send(:itsm_service_desk_name, nil)).to eq('Account Portal Name')
    end
  end

  describe 'msp_service_desk_name', account_mode: :msp do
    it 'returns the portal name when a portal is provided' do
      portal = double('Portal', name: 'Portal Name')
      expect(account_common_methods_helper.send(:msp_service_desk_name, portal)).to eq('Portal Name')
    end

    it 'falls back to the first member workspace portal name when portal is nil' do
      mock_user = double('user')
      mock_workspace = double('workspace')
      mock_portal = double('portal', name: 'MSP Member Portal')
      allow(::User).to receive(:current).and_return(mock_user)
      allow(mock_user).to receive_message_chain(:member_workspaces, :first).and_return(mock_workspace)
      allow(mock_workspace).to receive(:portal).and_return(mock_portal)

      expect(account_common_methods_helper.send(:msp_service_desk_name, nil)).to eq('MSP Member Portal')
    end

    it 'returns nil when portal is nil and the user has no member workspaces' do
      mock_user = double('user')
      allow(::User).to receive(:current).and_return(mock_user)
      allow(mock_user).to receive_message_chain(:member_workspaces, :first).and_return(nil)

      expect(account_common_methods_helper.send(:msp_service_desk_name, nil)).to be_nil
    end
  end

  describe '.fetch' do
    context 'when in MSP mode', account_mode: :msp do
      it 'returns msp_full_domain for full_domain key' do
        mock_user = double('user')
        mock_workspace = double('workspace')
        mock_portal = double('portal', host: 'msp-portal.example.com')

        allow(::User).to receive(:current).and_return(mock_user)
        allow(mock_user).to receive(:member_workspaces).and_return([mock_workspace])
        allow(mock_workspace).to receive(:portal).and_return(mock_portal)

        result = described_class.fetch('full_domain')
        expect(result).to eq('msp-portal.example.com')
      end

      it 'returns msp_service_desk_name for service_desk_name key' do
        mock_user = double('user')
        mock_workspace = double('workspace')
        mock_portal = double('portal', name: 'MSP Service Desk')

        allow(::User).to receive(:current).and_return(mock_user)
        allow(mock_user).to receive(:member_workspaces).and_return([mock_workspace])
        allow(mock_workspace).to receive(:portal).and_return(mock_portal)

        result = described_class.fetch('service_desk_name')
        expect(result).to eq('MSP Service Desk')
      end

      it 'returns msp_default_friendly_email for default_friendly_email key' do
        mock_user = double('user')
        mock_workspace = double('workspace', default_friendly_email: 'msp@example.com')

        allow(::User).to receive(:current).and_return(mock_user)
        allow(mock_user).to receive(:member_workspaces).and_return([mock_workspace])

        result = described_class.fetch('default_friendly_email')
        expect(result).to eq('msp@example.com')
      end

      it 'handles nil workspace in msp_full_domain' do
        mock_user = double('user')

        allow(::User).to receive(:current).and_return(mock_user)
        allow(mock_user).to receive(:member_workspaces).and_return([])

        result = described_class.fetch('full_domain')
        expect(result).to be_nil
      end

      it 'handles nil workspace in msp_service_desk_name' do
        mock_user = double('user')

        allow(::User).to receive(:current).and_return(mock_user)
        allow(mock_user).to receive(:member_workspaces).and_return([])

        result = described_class.fetch('service_desk_name')
        expect(result).to be_nil
      end

      it 'handles nil portal in msp_full_domain' do
        mock_user = double('user')
        mock_workspace = double('workspace', portal: nil)

        allow(::User).to receive(:current).and_return(mock_user)
        allow(mock_user).to receive(:member_workspaces).and_return([mock_workspace])

        result = described_class.fetch('full_domain')
        expect(result).to be_nil
      end

      it 'handles nil portal in msp_service_desk_name' do
        mock_user = double('user')
        mock_workspace = double('workspace', portal: nil)

        allow(::User).to receive(:current).and_return(mock_user)
        allow(mock_user).to receive(:member_workspaces).and_return([mock_workspace])

        result = described_class.fetch('service_desk_name')
        expect(result).to be_nil
      end
    end

    context 'when in ITSM mode', account_mode: :itsm do
      it 'returns itsm_full_domain for full_domain key' do
        allow_any_instance_of(Account).to(receive(:full_domain).and_return('itsm.example.com'))

        result = described_class.fetch('full_domain')
        expect(result).to eq('itsm.example.com')
      end

      it 'returns itsm_service_desk_name for service_desk_name key' do
        allow_any_instance_of(Account).to(receive(:portal_name).and_return('ITSM Service Desk'))

        result = described_class.fetch('service_desk_name')
        expect(result).to eq('ITSM Service Desk')
      end

      it 'returns itsm_default_friendly_email for default_friendly_email key' do
        allow_any_instance_of(Account).to(receive(:default_friendly_email).and_return('itsm@example.com'))

        result = described_class.fetch('default_friendly_email')
        expect(result).to eq('itsm@example.com')
      end
    end
  end
end
