# frozen_string_literal: true

require 'spec_helper'

::RSpec.describe ::WorkspaceStrategies::Helpers::User, type: :helper do
  let(:user_helper) { described_class }

  describe '#msp_client_params_inclusion' do
    it '#should return user model only' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(Workspace.new(name: 'test', display_id: 126))
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
      allow_any_instance_of(Account).to receive(:helpdesk_permissible_domains).and_return([HelpdeskPermissibleDomain.new(domain: 'checking.com')])
      result = user_helper.send(:msp_client_params_inclusion, 'test@user.com')
      expect(result[:client_name]).to eq('test')
    end

    it '#should return client name as nil when ' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(Workspace.new(name: 'test', display_id: 126))
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return(['checking.com'])
      result = user_helper.send(:msp_client_params_inclusion, 'test@user.com')
      expect(result[:client_name]).to eq(nil)
    end

    it '#should return client name as nil when ' do
      allow_any_instance_of(Account).to receive(:msp_client).and_return(nil)
      result = user_helper.send(:msp_client_params_inclusion, 'test@user.com')
      expect(result[:client_name]).to eq(nil)
    end
  end

  describe '#itsm_client_params_inclusion' do
    it '#should return user model only' do
      result = user_helper.send(:itsm_client_params_inclusion, 'test@user.com')
      expect(result).to eq({})
    end
  end

  describe '#msp_user_activation_params' do
    it '#should return user activation params for seeding' do
      result = user_helper.send(:msp_user_activation_params)
      expect(result[:agent_subject_template]).to eq('Activate your {{service_desk_name}} account')
    end
  end

  describe '#itsm_user_activation_params' do
    it '#should return user activation params for seeding' do
      result = user_helper.send(:itsm_user_activation_params)
      expect(result[:agent_subject_template]).to eq('{{portal_name}} user activation')
    end
  end

  describe '#msp_user_action_admin_notification_params' do
    it '#should return user action admin notification params for agent reactivate' do
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:portal).and_return(Portal.new(name: 'test', portal_url: 'test.com'))
      result = user_helper.send(:msp_user_action_admin_notification_params, User.new, 'reactivate')
      expect(result[:portal_name]).to eq('test')
    end

    it '#should return user action admin notification params for agent reactivate when portal is empty' do
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:portal).and_return(nil)
      result = user_helper.send(:msp_user_action_admin_notification_params, User.new, 'reactivate')
      expect(result[:portal_name]).to eq(nil)
    end

    it '#should return user action admin notification params for agent forgot' do
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:portal).and_return(nil)
      result = user_helper.send(:msp_user_action_admin_notification_params, User.new(name: 'sample'), 'forgot')
      expect(result[:model_name]).to eq('sample')
    end

    it '#should return user action admin notification params for agent reactivate when main portal' do
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:portal).and_return(Portal.new(name: 'test', portal_url: 'test.com'))
      allow_any_instance_of(Portal).to receive(:main_portal?).and_return(true)
      allow_any_instance_of(Portal).to receive(:account).and_return(Account.new)
      allow_any_instance_of(Account).to receive(:host).and_return('some.freshservice.com')
      result = user_helper.send(:msp_user_action_admin_notification_params, User.new, 'reactivate')
      expect(result[:portal_url]).to eq('some.freshservice.com')
    end

    it '#should return user action admin notification params for agent reactivate when secondary portal' do
      allow_any_instance_of(User).to receive(:client).and_return(Workspace.new)
      allow_any_instance_of(Workspace).to receive(:portal).and_return(Portal.new(name: 'test', portal_url: 'test.com'))
      allow_any_instance_of(Portal).to receive(:main_portal?).and_return(false)
      result = user_helper.send(:msp_user_action_admin_notification_params, User.new, 'reactivate')
      expect(result[:portal_url]).to eq('test.com')
    end
  end

  describe '#itsm_user_action_admin_notification_params' do
    it '#should return empty hash for reactivate additional params' do
      result = user_helper.send(:itsm_user_action_admin_notification_params, User.new, 'reactivate')
      expect(result).to eq({})
    end
  end

  describe '#msp_agent_forgot_admin_subject' do
    it '#should return translation path for agent forgot admin notification' do
      expect(user_helper.send(:msp_agent_forgot_admin_subject)).to eq('mailer_notifier.security_notification.agent_delete.subject_for_msp')
    end
  end

  describe '#itsm_agent_forgot_admin_subject' do
    it '#should return translation path for agent forgot admin notification' do
      expect(user_helper.send(:itsm_agent_forgot_admin_subject)).to eq('mailer_notifier.security_notification.agent_delete.subject')
    end
  end

  describe '#msp_portal' do
    it '#should return portal if user is nil' do
      @portal = @account.main_portal
      expect(user_helper.send(:msp_portal, @portal, nil)).to eq(@portal)
    end
  end

  describe '#msp_agent_group_hash' do
    it 'should return empty hash for agent group' do
      result = user_helper.send(:msp_agent_group_hash)
      expect(result).to eq({})
    end
  end

  describe '#itsm_lookup_name_details' do
    it 'should return unescaped HTML name details for ITSM' do
      user = User.new
      allow(user).to receive(:name_details).and_return('John &amp; Jane Doe')
      result = user_helper.send(:itsm_lookup_name_details, user)
      expect(result).to eq('John & Jane Doe')
    end

    it 'should raise TypeError when name_details is nil' do
      user = User.new
      allow(user).to receive(:name_details).and_return(nil)
      expect { user_helper.send(:itsm_lookup_name_details, user) }.to raise_error(TypeError, 'no implicit conversion of nil into String')
    end

    it 'should handle empty name_details' do
      user = User.new
      allow(user).to receive(:name_details).and_return('')
      result = user_helper.send(:itsm_lookup_name_details, user)
      expect(result).to eq('')
    end
  end

  describe '#msp_lookup_name_details' do
    let(:user) { User.new }
    let(:account) { Account.new }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when msp_ws_multi_select is enabled' do
      before do
        allow(account).to receive(:msp_ws_multi_select?).and_return(true)
      end

      it 'should return user name when msp_ws_multi_select is true' do
        allow(user).to receive(:name).and_return('John Doe')
        result = user_helper.send(:msp_lookup_name_details, user)
        expect(result).to eq('John Doe')
      end
    end

    context 'when msp_ws_multi_select is disabled' do
      before do
        allow(account).to receive(:msp_ws_multi_select?).and_return(false)
      end

      it 'should return unescaped HTML name details when msp_ws_multi_select is false' do
        allow(user).to receive(:name_details).and_return('John &amp; Jane Doe')
        result = user_helper.send(:msp_lookup_name_details, user)
        expect(result).to eq('John & Jane Doe')
      end

      it 'should raise TypeError when name_details is nil and msp_ws_multi_select is false' do
        allow(user).to receive(:name_details).and_return(nil)
        expect { user_helper.send(:msp_lookup_name_details, user) }.to raise_error(TypeError, 'no implicit conversion of nil into String')
      end

      it 'should handle empty name_details when msp_ws_multi_select is false' do
        allow(user).to receive(:name_details).and_return('')
        result = user_helper.send(:msp_lookup_name_details, user)
        expect(result).to eq('')
      end
    end
  end
end
