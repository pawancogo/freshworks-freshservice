# frozen_string_literal: false

describe Users::Activator do
  include Users::Activator
  include UsersHelper
  include EmailHelper

  context 'Agent addition/removal email notifications' do
    before_all do
      @account&.make_current
      @account&.main_portal&.make_current
      @account.email_notifications.where(notification_type: EmailHelper::WORKSPACE_NOTIFICATION_TYPES)&.destroy_all
      Itil::EmailNotification.seed_many(:account_id, :notification_type, workspace_notifications)
    end

    it 'test agent addition to workspace' do
      user = add_test_agent(@account)
      response = deliver_agent_addition_or_removal(nil, false, true, 'HR-WS', user, @account&.primary_email_config)
      expect(response.nil?).to eq(false)
    end

    it 'test agent removal from workspace' do
      user = add_test_agent(@account)
      response = deliver_agent_addition_or_removal(nil, false, false, 'IT-WS', user, @account&.primary_email_config)
      expect(response.nil?).to eq(false)
    end

    it 'test agent removal from workspace if notification disabled' do
      notification = @account.email_notifications.find_by(notification_type: EmailNotification::AGENT_REMOVED_FROM_WORKSPACE)
      notification.agent_notification = false
      notification.save!
      user = add_test_agent(@account)
      response = deliver_agent_addition_or_removal(nil, false, false, 'IT-WS', user, @account&.primary_email_config)
      expect(response.nil?).to eq(true)
    end
  end

  context 'email notifaication not present' do
    it 'test agent removal from workspace if notification not present' do
      @account.email_notifications.where(notification_type: EmailHelper::WORKSPACE_NOTIFICATION_TYPES)&.destroy_all
      user = add_test_agent(@account)
      response = deliver_agent_addition_or_removal(nil, false, false, 'IT-WS', user, @account&.primary_email_config)
      expect(response.nil?).to eq(true)
    end
  end

  context 'Deliver account activation email for users signing up for the first time' do
    before_all do
      @account&.make_current
      @account&.main_portal&.make_current
    end

    it 'should Deliver account activation email when freshid integration is enabled' do
      user = add_test_agent(@account).make_current
      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freshid_enabled?).and_return(true)
      response = user.deliver_account_activation
      expect(response.nil?).to eq(false)
    end

    it 'should Deliver account activation email when freshid integration is disabled' do
      user = add_test_agent(@account).make_current
      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(false)
      response = user.deliver_account_activation
      expect(response.nil?).to eq(false)
    end
  end

  context 'Mark user as verified' do
    before_all do
      @account&.make_current
      @account&.main_portal&.make_current
    end

    it 'validate strong passwrod' do
      user = add_test_agent(@account).make_current
      response = validate_password?('IndiaDummy@123', user.name, user.email)
      expect(response).to eq(true)
    end
    it 'validate weak passwrod' do
      user = add_test_agent(@account).make_current
      response = validate_password?('IndiaDummy', user.name, user.email)
      expect(response).to eq(false)
    end
    it 'validate name as password' do
      user = add_test_agent(@account).make_current
      response = validate_password?(user.name + '@I2', user.name, user.email)
      expect(response).to eq(false)
    end
    it 'validate email as password' do
      user = add_test_agent(@account).make_current
      response = validate_password?(user.email + '@G2', user.name, user.email)
      expect(response).to eq(false)
    end
    it 'validate weak password with less than 8 chars' do
      user = add_test_agent(@account).make_current
      response = validate_password?('TEST', user.name, user.email)
      expect(response).to eq(false)
    end
    it 'freshid_activation_url_for_user without send_reponse' do
      user = add_new_user(@account).make_current
      user.string_uc05 = '2121331214121213412'
      user.save
      activation__response = Freshid::V2::ResponseHandler.new(GRPC::BadStatus.new(3, 'alreadyyy_activated'), 13, true)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      allow_any_instance_of(Account).to receive(:freshid_integration_enabled?).and_return(true)
      allow_any_instance_of(Account).to(receive(:freshid_org_v2_enabled?).and_return(true))
      allow_any_instance_of(Account).to receive(:freshid_enabled?).and_return(true)
      user.build_freshid_authorization(uid: '2121331214121213412')
      response = user.deliver_account_activation
      expect(response.nil?).to eq(false)
    end
    it 'handle_activation_failure without different fid resp' do
      add_test_agent(@account).make_current
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
      activation__response = Freshid::V2::ResponseHandler.new(GRPC::BadStatus.new(3, 'alreadyyy_activated'), 13, true)
      allow(Freshid::V2::Models::UserHash).to receive(:create_activation_hash).and_return(activation__response)
      response = handle_activation_failure(activation__response)
      expect(response).to eq(false)
    end
  end

  context 'Deliver activation instructions with custom email config' do
    before_all do
      @account&.make_current
      @account&.main_portal&.make_current
      @portal = @account.main_portal
      @user = add_test_agent(@account).make_current
    end

    it 'should use custom email config if present in Redis' do

      custom_email_config = double('EmailConfig', friendly_email: 'custom@example.com', id: 123)
      allow(BaseRedis).to receive(:get_key).and_return(custom_email_config.id)
      allow(Account.current.email_configs).to receive(:find_by).with(id: custom_email_config.id).and_return(custom_email_config)
      allow(Account.current).to receive(:er_conf_user_notification?).and_return(true)

      e_notification = double('EmailNotification')
      allow(e_notification).to receive(:get_agent_template).and_return(['Agent Subject', 'Agent Template'])
      allow(e_notification).to receive(:get_requester_template).and_return(['Requester Subject', 'Requester Template'])
      allow(e_notification).to receive(:agent_notification?).and_return(true) # Stub the missing method
      allow(Account.current.email_notifications).to receive(:find_by)
                                                      .with(notification_type: EmailNotification::USER_ACTIVATION)
                                                      .and_return(e_notification)
      response = @user.deliver_activation_instructions!(@portal, false)
      # Assertions
      expect(response.nil?).to eq(false)
      expect(custom_email_config.friendly_email).to eq('custom@example.com')
    end

    it 'should use default email configuration when custom is not present in redis' do
      allow(Account.current).to receive(:er_conf_user_notification?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return(nil)

      mail_config = double('MailConfig', friendly_email: 'default@example.com')
      allow(self).to receive(:mail_configs).and_return(mail_config)

      response = @user.deliver_activation_instructions!(@portal, false)

      expect(response).to be_truthy
      expect(mail_config.friendly_email).to eq('default@example.com')
    end
    it 'should fall back to default email config if notifications are disabled' do
      custom_email_config = double('EmailConfig', friendly_email: 'custom@example.com', id: 123)
      allow(BaseRedis).to receive(:get_key).and_return(custom_email_config.id)

      allow(Account.current).to receive(:er_conf_user_notification?).and_return(false)

      mail_config = double('MailConfig', friendly_email: 'default@example.com')
      allow(self).to receive(:mail_configs).and_return(mail_config)
      response = @user.deliver_activation_instructions!(@portal, false)

      expect(response).to be_truthy
      expect(mail_config.friendly_email).to eq('default@example.com')
    end
    # Invitation flow : deliver_user_invitation!
    it 'should use custom email config if present in Redis and flag is enable and config is present in redis' do
      custom_email_config_id = 123
      allow(BaseRedis).to receive(:get_key).and_return(custom_email_config_id)

      custom_email_config = double('EmailConfig', friendly_email: 'custom@example.com', id: custom_email_config_id)
      allow(Account.current.email_configs).to receive(:find_by).with(id: custom_email_config_id).and_return(custom_email_config)
      allow(Account.current).to receive(:er_conf_user_notification?).and_return(true)
      e_notification = double('EmailNotification')
      allow(e_notification).to receive(:get_agent_template).and_return(['Agent Subject', 'Agent Template'])
      allow(e_notification).to receive(:get_requester_template).and_return(['Requester Subject', 'Requester Template'])
      allow(Account.current.email_notifications).to receive(:find_by).with(notification_type: EmailNotification::USER_INVITATION_FRESHID).and_return(e_notification)

      response = @user.deliver_user_invitation!

      # Assertions
      expect(response).not_to be_nil
      expect(custom_email_config.friendly_email).to eq('custom@example.com')
    end
    it 'should use default email config if flag is enable but config is not present in redis' do
      allow(Account.current).to receive(:er_conf_user_notification?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return(nil)
      default_email_config = double('EmailConfig', friendly_email: 'default@example.com', id: 999)
      allow(@portal).to receive(:main_portal).and_return(true)
      allow(Account.current).to receive(:primary_email_config).and_return(default_email_config)
      allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')

      e_notification = double('EmailNotification')
      allow(e_notification).to receive(:get_agent_template).and_return(['Agent Subject', 'Agent Template'])
      allow(e_notification).to receive(:get_requester_template).and_return(['Requester Subject', 'Requester Template'])
      allow(Account.current.email_notifications).to receive(:find_by)
                                                      .with(notification_type: EmailNotification::USER_INVITATION_FRESHID)
                                                      .and_return(e_notification)

      allow(UserNotifier).to receive(:send_with_sidekiq)

      @user.deliver_user_invitation!
      # Assertions
      expect(UserNotifier).to have_received(:send_with_sidekiq).with(
        :user_invitation,
        @user,
        hash_including(reply_email: 'default@example.com'),
        default_email_config,
        EmailNotification::USER_INVITATION_FRESHID
      )
    end
    it 'should use default email config when custom notifications flag is disabled' do
      # Mocks
      allow(Account.current).to receive(:er_conf_user_notification?).and_return(false) # Custom config is disabled

      default_email_config = double('EmailConfig', friendly_email: 'default@example.com', id: 999)
      allow(@portal).to receive(:main_portal).and_return(true)
      allow(Account.current).to receive(:primary_email_config).and_return(default_email_config)
      allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')

      e_notification = double('EmailNotification')
      allow(e_notification).to receive(:get_agent_template).and_return(['Agent Subject', 'Agent Template'])
      allow(e_notification).to receive(:get_requester_template).and_return(['Requester Subject', 'Requester Template'])
      allow(Account.current.email_notifications).to receive(:find_by)
                                                      .with(notification_type: EmailNotification::USER_INVITATION_FRESHID)
                                                      .and_return(e_notification)

      allow(UserNotifier).to receive(:send_with_sidekiq)

      @user.deliver_user_invitation!
      # Assertions
      expect(UserNotifier).to have_received(:send_with_sidekiq).with(
        :user_invitation,
        @user,
        hash_including(reply_email: 'default@example.com'),
        default_email_config,
        EmailNotification::USER_INVITATION_FRESHID
      )
    end
    it 'should use portal email config when portal.main_portal is false' do
      # Mocks
      allow(Account.current).to receive(:er_conf_user_notification?).and_return(false) # Custom notifications disabled

      # Mock portal with main_portal = false
      portal_email_config = double('EmailConfig', friendly_email: 'portal@example.com', id: 888)
      allow(@portal).to receive(:main_portal).and_return(false)
      allow(@portal).to receive(:friendly_email).and_return('portal@example.com')
      allow(@portal).to receive(:primary_email_config).and_return(portal_email_config)

      # Mock EmailNotification
      e_notification = double('EmailNotification')
      allow(e_notification).to receive(:get_agent_template).and_return(['Agent Subject', 'Agent Template'])
      allow(e_notification).to receive(:get_requester_template).and_return(['Requester Subject', 'Requester Template'])
      allow(Account.current.email_notifications).to receive(:find_by)
                                                      .with(notification_type: EmailNotification::USER_INVITATION_FRESHID)
                                                      .and_return(e_notification)

      # Mock UserNotifier to verify it is called with portal config
      allow(UserNotifier).to receive(:send_with_sidekiq)

      # Invoke the method
      @user.deliver_user_invitation!

      # Assertions
      expect(UserNotifier).to have_received(:send_with_sidekiq).with(
        :user_invitation,
        @user,
        hash_including(reply_email: 'portal@example.com'), # Should use portal friendly email
        portal_email_config, # Should use portal primary email config
        EmailNotification::USER_INVITATION_FRESHID
      )
    end

    context 'User activation email when MSP mode is enabled', account_mode: :msp do
      it 'should use default email config when custom notifications flag is disabled' do
        allow(Account.current).to receive(:er_conf_user_notification?).and_return(false)
        default_email_config = double('EmailConfig', friendly_email: 'default@example.com', id: 999)
        default_workspace = double('Workspace', id:111)
        allow(@portal).to receive(:main_portal).and_return(true)
        allow(Account.current).to receive(:primary_email_config).and_return(default_email_config)
        allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')
        allow(@user).to receive(:client).and_return(default_workspace)
        allow(default_workspace).to receive(:portal).and_return(@portal)
        e_notification = double('EmailNotification')
        allow(e_notification).to receive(:get_agent_template).and_return(['Agent Subject', 'Agent Template'])
        allow(e_notification).to receive(:get_requester_template).and_return(['Requester Subject', 'Requester Template'])
        allow(Account.current.email_notifications).to receive(:find_by)
                                                        .with(notification_type: EmailNotification::USER_INVITATION_FRESHID)
                                                        .and_return(e_notification)

        allow(UserNotifier).to receive(:send_with_sidekiq)

        @user.deliver_user_invitation!
        expect(UserNotifier).to have_received(:send_with_sidekiq).with(
          :user_invitation,
          @user,
          hash_including(reply_email: 'default@example.com'),
          default_email_config,
          EmailNotification::USER_INVITATION_FRESHID
        )
      end
      it 'does nothing when portal is nil for invitation email' do
        allow(WorkspaceStrategies::Helpers::User).to receive(:fetch).with('portal', nil, @user).and_return(nil)
        expect(UserNotifier).not_to receive(:send_with_sidekiq)
        @user.deliver_user_invitation!
      end
      it 'should use default email config when contact activation with no portal' do
        default_email_config = double('EmailConfig', friendly_email: 'default@example.com', id: 999)
        allow(@portal).to receive(:main_portal).and_return(true)
        allow(Account.current).to receive(:primary_email_config).and_return(default_email_config)
        allow(Account.current).to receive(:default_friendly_email).and_return('default@example.com')
        @user.deliver_contact_activation(@portal)
        expect(UserNotifier).not_to receive(:send_with_sidekiq)
      end
      it 'does nothing when portal is nil for contact activation email' do
        allow(WorkspaceStrategies::Helpers::User).to receive(:fetch).with('portal', nil, @user).and_return(nil)
        expect(UserNotifier).not_to receive(:send_with_sidekiq)
        @user.deliver_contact_activation(nil)
      end
      it 'does nothing when portal is nil for contact activation email2' do
        allow(WorkspaceStrategies::Helpers::User).to receive(:fetch).with('portal', nil, @user).and_return(nil)
        expect(UserNotifier).not_to receive(:send_with_sidekiq)
        @user.deliver_contact_activation_email(nil)
      end
      it 'does nothing when portal is nil for contact activation email' do
        default_workspace = double('Workspace', id:111)
        allow(@user).to receive(:client).and_return(default_workspace)
        allow(default_workspace).to receive(:portal).and_return(@portal)
        expect(UserNotifier).not_to receive(:send_with_sidekiq)
        @user.deliver_contact_activation(nil)
      end
    end

    context 'get workspace' do
      it 'returns workspace_id when user belongs to workspace' do
        default_workspace = double('Workspace', id:111)
        allow_any_instance_of(User).to(receive(:member_workspaces).and_return([default_workspace]))
        result = send(:get_workspace, @user)
        expect(result).to eq(default_workspace)
      end

      it 'returns global workspace when user does not belong to workspace' do
        result = send(:get_workspace, nil)
        expect(result).to eq(Workspace.global_workspace)
      end

      it 'returns workspace_id when user belongs to workspace and is called from user model' do
        default_workspace = double('Workspace', id:111)
        allow_any_instance_of(User).to(receive(:member_workspaces).and_return([default_workspace]))
        result = @user.send(:get_workspace, nil)
        expect(result).to eq(default_workspace)
      end

      it 'returns global workspace when user does not belong to any workspace' do
        allow_any_instance_of(User).to(receive(:member_workspaces).and_return([]))
        result = @user.send(:get_workspace, nil)
        expect(result).to eq(Workspace.global_workspace)
      end
    end
  end
end
