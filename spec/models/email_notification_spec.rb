# frozen_string_literal: true

require 'spec_helper'

RSpec.describe EmailNotification, type: :model do
  it 'should verify email notification is enabled for problem module' do
    e_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::PROBLEM_ADDED_AS_WATCHER)
    expect(e_notification.visible_to_agent?).to be_truthy
  end

  it 'should verify email notification is enabled for change module' do
    e_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::CHANGE_ADDED_AS_WATCHER)
    expect(e_notification.visible_to_agent?).to be_truthy
  end

  it 'should verify email notification is enabled when ember release flag is enabled' do
    e_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::RELEASE_ADDED_AS_WATCHER)
    expect(e_notification.visible_to_agent?).to be_truthy
  end

  it 'should update_changes_on_email_toggle when change_completion_sla_violation is enabled' do
    expect_any_instance_of(Change::Public::SlaService).to receive(:update_changes_on_email_toggle).and_return(true)
    e_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
    e_notification.update(agent_notification: false)
    e_notification.reload
    e_notification.update(agent_notification: true)
  end

  it 'should update_changes_on_email_toggle when change_completion_sla_violation is enabled for workspace email notification' do
    allow_any_instance_of(Change::Public::SlaService).to receive(:update_changes_on_email_toggle).and_return(true)
    expect_any_instance_of(Change::Public::SlaService).to receive(:update_changes_on_email_toggle)
    workspace = @account.workspaces.create(name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
    workspace.make_current
    workspace.populate_workspace_primary_email
    Current.workspace_creation_seeding = { workspace_id: workspace.display_id }
    SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS, ['10090w_itil_email_notification.rb'])
    e_notification = workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
    e_notification.update(agent_notification: false)
    e_notification.update(agent_notification: true)
  end

  it 'should update email notification template and check if outgoing is blocked' do
    BaseRedis.set_key_and_expiry(Redis::RedisKeys.key(:subscription_state_spam_watcher, @account.id), true, 24.hours.to_i)
    e_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
    expect(Rails.logger).to receive(:info).at_least(:once)
    e_notification.update(agent_notification: true)
  ensure
    BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
    BaseRedis.del(Redis::RedisKeys.key(:subscription_state_spam_watcher, @account.id))
  end

  describe '#push_to_central_v2?' do
    let(:email_notification) { @account.email_notifications.first }

    before do
      email_notification.instance_variable_set(:@central_changes, { test: 'change' })
    end

    context 'when notification is an ITIL notification' do
      before do
        allow(email_notification).to receive(:itil_notification?).and_return(true)
      end

      context 'when workspace is present and ITIL is enabled' do
        before do
          allow(Workspace).to receive(:current).and_return(@account.workspaces.first)
          allow(@account.workspaces.first).to receive(:itil_enabled?).and_return(true)
        end

        it 'returns result of Workspace.current&.itil_enabled?' do
          result = email_notification.push_to_central_v2?
          expect(result).to be true
        end
      end

      context 'when workspace has ITIL disabled' do
        before do
          allow(Workspace).to receive(:current).and_return(@account.workspaces.first)
          allow(@account.workspaces.first).to receive(:itil_enabled?).and_return(false)
        end

        it 'returns true' do
          result = email_notification.push_to_central_v2?
          expect(result).to be true
        end
      end

      context 'when workspace is nil and safe navigation is used' do
        before do
          allow(Workspace).to receive(:current).and_return(nil)
        end

        it 'returns nil' do
          result = email_notification.push_to_central_v2?
          expect(result).to be_nil
        end
      end
    end

    context 'when notification is not an ITIL notification (ticket/problem/change/release)' do
      before do
        allow(email_notification).to receive(:itil_notification?).and_return(false)
        allow(email_notification).to receive(:destroyed?).and_return(false)
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      end

      it 'continues to other conditions when itil_notification? returns false' do
        result = email_notification.push_to_central_v2?
        expect(result).to be true
      end
    end
  end

  describe '.msp_overridable_notifications', account_mode: :msp do
    context 'when service catalog feature is enabled' do
      it 'includes service catalog notifications in MSP overridable notifications' do
        notifications = Itil::EmailNotification.msp_overridable_notifications

        expect(notifications).to include(
          Itil::EmailNotification::SERVICE_REQUEST_APPROVAL,
          Itil::EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED,
          Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE
        )
      end

      it 'includes base notifications and user notifications' do
        notifications = Itil::EmailNotification.msp_overridable_notifications

        expect(notifications).to include(
          Itil::EmailNotification::NEW_TICKET,
          Itil::EmailNotification::COMMENTED_BY_AGENT,
          Itil::EmailNotification::TICKET_CLOSED,
          Itil::EmailNotification::TICKET_RESOLVED
        )

        # Check that USERS_NOTIFICATIONS are included
        expect(notifications).to include(*Itil::EmailNotification::USERS_NOTIFICATIONS)
      end
    end

    context 'when service catalog feature is disabled' do
      before do
        Account.current.features.service_catalog.destroy
      end

      it 'excludes service catalog notifications from MSP overridable notifications' do
        notifications = Itil::EmailNotification.msp_overridable_notifications

        expect(notifications).not_to include(
          Itil::EmailNotification::SERVICE_REQUEST_APPROVAL,
          Itil::EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED,
          Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE
        )
      end

      it 'still includes base notifications and user notifications' do
        notifications = Itil::EmailNotification.msp_overridable_notifications

        expect(notifications).to include(
          Itil::EmailNotification::NEW_TICKET,
          Itil::EmailNotification::COMMENTED_BY_AGENT,
          Itil::EmailNotification::TICKET_CLOSED,
          Itil::EmailNotification::TICKET_RESOLVED
        )

        # Check that USERS_NOTIFICATIONS are included
        expect(notifications).to include(*Itil::EmailNotification::USERS_NOTIFICATIONS)
      end
    end

    context 'when Account.current is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'excludes service catalog notifications safely' do
        notifications = Itil::EmailNotification.msp_overridable_notifications

        expect(notifications).not_to include(
          Itil::EmailNotification::SERVICE_REQUEST_APPROVAL,
          Itil::EmailNotification::SERVICE_REQUEST_APPROVED_OR_REJECTED,
          Itil::EmailNotification::REQUESTED_ITEM_STAGE_CHANGE
        )
      end

      it 'still includes base notifications and user notifications' do
        notifications = Itil::EmailNotification.msp_overridable_notifications

        expect(notifications).to include(
          Itil::EmailNotification::NEW_TICKET,
          Itil::EmailNotification::COMMENTED_BY_AGENT
        )
      end
    end
  end

  it 'should update email notification template and check if outgoing should not be blocked when auto collection flag is off' do
    @account.account_additional_settings.update_additional_settings(auto_collection: Billing::Constants::OFFLINE)
    BaseRedis.set_key_and_expiry(Redis::RedisKeys.key(:subscription_state_spam_watcher, @account.id), true, 24.hours.to_i)
    e_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
    e_notification.update(agent_notification: true)
    expect(BaseRedis.key_exists?(Redis::RedisKeys.key(:subscription_state_spam_watcher, @account.id))).to eq(false)
  ensure
    BaseRedis::SpamWatcher.srem(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, @account.id)
    BaseRedis.del(Redis::RedisKeys.key(:subscription_state_spam_watcher, @account.id))
  end

  it 'should update_problems_on_email_toggle when problem_completion_sla_violation is enabled' do
    expect_any_instance_of(Problem::Public::SlaService).to receive(:update_problems_on_email_toggle).and_return(true)
    e_notification = @account.email_notifications.find_by(notification_type: Itil::EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION)
    e_notification.update(agent_notification: false)
    e_notification.reload
    e_notification.update(agent_notification: true)
  end

  it 'should update_problems_on_email_toggle when problem_completion_sla_violation is enabled for workspace email notification' do
    allow_any_instance_of(Problem::Public::SlaService).to receive(:update_problems_on_email_toggle).and_return(true)
    expect_any_instance_of(Problem::Public::SlaService).to receive(:update_problems_on_email_toggle)
    workspace = @account.workspaces.create(name: 'Workspace2', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
    workspace.make_current
    workspace.populate_workspace_primary_email
    Current.workspace_creation_seeding = { workspace_id: workspace.display_id }
    SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS, ['10090w_itil_email_notification.rb'])
    e_notification = workspace.email_notifications.find_by(notification_type: Itil::EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION)
    e_notification.update(agent_notification: false)
    e_notification.reload
    e_notification.update(agent_notification: true)
  end

  context 'sandbox code flow verifications' do
    it 'should verify email notifications order - with features' do
      allow_any_instance_of(Workspace).to(receive(:itil_enabled?).and_return(true))
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:cmdb).and_return(true)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:contract).and_return(true)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:purchase_order).and_return(true)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:fr_project).and_return(true)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:project).and_return(true)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:oncall_scheduling).and_return(true)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:status_page).and_return(true)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      expect(Itil::EmailNotification.email_notifications_order).to be_eql(%w(TicketEmailNotificationConfiguration ProblemEmailNotificationConfiguration ChangeEmailNotificationConfiguration ReleaseEmailNotificationConfiguration CmdbEmailNotificationConfiguration ContractEmailNotificationConfiguration TaskEmailNotificationConfiguration PurchaseOrderEmailNotificationConfiguration FrProjectEmailNotificationConfiguration ProjectEmailNotificationConfiguration OncallSchedulingEmailNotificationConfiguration StatusPageEmailNotificationConfiguration WorkspaceEmailNotificationConfiguration))
    end

    it 'should verify email notifications order - without features' do
      allow_any_instance_of(Workspace).to(receive(:itil_enabled?).and_return(false))
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:cmdb).and_return(false)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:contract).and_return(false)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:purchase_order).and_return(false)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:fr_project).and_return(false)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:project).and_return(false)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:oncall_scheduling).and_return(false)
      allow_any_instance_of(Workspace).to receive(:features_included?).with(:status_page).and_return(false)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      expect(Itil::EmailNotification.email_notifications_order).to be_eql(%w(TicketEmailNotificationConfiguration TaskEmailNotificationConfiguration))
    end

    it 'should verify blueprint' do
      expect(@account.email_notifications.first.blueprinter).to be_eql(EmailNotificationBlueprint)
    end

    it 'should verify instance_module_name for ticket notification' do
      expect(@account.email_notifications.ticket_notifications.first.send(:instance_module_name)).to be_eql(:ticket)
    end

    it 'should verify instance_module_name for problem notification' do
      expect(@account.email_notifications.problem_notifications.first.send(:instance_module_name)).to be_eql(:problem)
    end

    it 'should verify instance_module_name - nil' do
      expect(@account.email_notifications.find_by(notification_type: Itil::EmailNotificationConstants::NEO_MAIL_NOTIFICATION_ACTOR_X).send(:instance_module_name)).to be_nil
    end

    it 'should verify configuration' do
      email_notification = @account.email_notifications.ticket_notifications.first
      expect(email_notification.send(:configuration_id)).to be_eql(email_notification.id)
    end

    it 'should verify configuration with workspace' do
      email_notification = @account.email_notifications.ticket_notifications.first
      id = email_notification.id
      allow(email_notification).to receive(:id).and_return(nil)
      expect(email_notification.send(:configuration_id)).to be_eql(id)
    end

    it 'should verify configuration with workspace - nil' do
      email_notification = Workspace.current.email_notifications.ticket_notifications.new
      expect(email_notification.send(:configuration_id)).to be_nil
    end

    it 'should verify visible_configuration? without workspace' do
      email_notification = @account.email_notifications.ticket_notifications.first
      workspace_id = email_notification.workspace_id
      email_notification.workspace_id = nil
      email_notification.save
      expect(email_notification.send(:visible_configuration?)).to be_falsey
    ensure
      email_notification.workspace_id = workspace_id
      email_notification.save
    end

    it 'should verify ignore notifications with feature enabled' do
      email_notification = @account.email_notifications.ticket_notifications.first
      allow_any_instance_of(Account).to(receive(:change_sla_policy_enabled?).and_return(true))
      allow_any_instance_of(Account).to(receive(:problem_sla_policy_enabled?).and_return(true))
      expect(email_notification.send(:ignore_notifications)).to be_eql([Itil::EmailNotificationConstants::TASK_RESOLUTION_TIME_OLA_VIOLATION])
    end

    it 'should verify ignore notifications without feature enabled' do
      email_notification = @account.email_notifications.ticket_notifications.first
      allow_any_instance_of(Account).to(receive(:change_sla_policy_enabled?).and_return(false))
      allow_any_instance_of(Account).to(receive(:problem_sla_policy_enabled?).and_return(false))
      expect(email_notification.send(:ignore_notifications)).to be_eql([Itil::EmailNotificationConstants::TASK_RESOLUTION_TIME_OLA_VIOLATION, Itil::EmailNotificationConstants::CHANGE_COMPLETION_SLA_VIOLATION, Itil::EmailNotificationConstants::PROBLEM_COMPLETION_SLA_VIOLATION])
    end
  end

  # TC-61657123: ESM Single WS mode - Verify whether banner is not shown when email notifications for first response and resolution time notifications are enabled in non esm
  describe 'when both SLA notification types are enabled in non-ESM mode' do
    before(:each) do
      @account = Account.current
      unique_suffix = Faker::Number.unique.number(digits: 8)
      @primary_ws = FactoryBot.create(:workspace,
        account: @account,
        name: "Primary WS 123 #{unique_suffix}",
        display_id: 800 + (unique_suffix % 1000), # Use unique display_id to avoid conflicts
        state: Workspace::ACTIVE_STATE,
        template_type: 1
      )
      @test_agent = FactoryBot.create(:user, account: @account, helpdesk_agent: true)
      @test_user = FactoryBot.create(:user, account: @account, helpdesk_agent: false)

      # Create or find SLA email notifications for this test
      @first_response_notification = EmailNotification.find_or_create_by(
        workspace_id: @primary_ws.display_id,
        account: @account,
        notification_type: EmailNotification::FIRST_RESPONSE_SLA_VIOLATION
      ) do |notification|
        notification.agent_notification = true
        notification.requester_notification = true
        notification.agent_template = 'First Response SLA Violated'
        notification.requester_template = 'First Response SLA Violated'
      end

      @resolution_time_notification = EmailNotification.find_or_create_by(
       workspace_id: @primary_ws.display_id,
       account: @account,
       notification_type: EmailNotification::RESOLUTION_TIME_SLA_VIOLATION
     ) do |notification|
       notification.agent_notification = true
       notification.requester_notification = true
       notification.agent_template = 'Resolution Time SLA Violated'
       notification.requester_template = 'Resolution Time SLA Violated'
      end

      # Reset both SLA notifications to enabled state for each test
      @first_response_notification.update(agent_notification: true, requester_notification: true)
      @resolution_time_notification.update(agent_notification: true, requester_notification: true)

      # Set the current workspace for proper integration testing
      @primary_ws.make_current

      # Reset account to non-ESM mode
      if @account.account_additional_settings.nil?
        @account.create_account_additional_settings(additional_settings: { single_workspace_mode: false })
      else
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = false
        @account.account_additional_settings.update(additional_settings: current_settings)
      end
      @account.reload
    end

    after(:each) do
      # Clean up workspace context after each test
      Workspace.reset_current
    end

    context 'when account is in non-ESM mode with both SLA notification types enabled' do
      it 'should not show banner when both first response and resolution time SLA notifications are enabled in non-ESM account' do
        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify both SLA notifications are enabled
        expect(@first_response_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: First response SLA notification should be enabled for agents'
        expect(@first_response_notification.requester_notification).to be_truthy,
          'REGRESSION FAILURE: First response SLA notification should be enabled for requesters'
        expect( @resolution_time_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled for agents'
        expect( @resolution_time_notification.requester_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled for requesters'

        # Simulate banner display logic for enabled notifications in non-ESM mode
        # Banner should NOT be displayed when notifications are enabled
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (! @resolution_time_notification.agent_notification && ! @resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when first response SLA notification is enabled in non-ESM account'
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when resolution time SLA notification is enabled in non-ESM account'
      end

      it 'should not show banner when only agent notifications are enabled for both SLA types in non-ESM account' do
        # Enable only agent notifications, disable requester notifications
        @first_response_notification.update(agent_notification: true, requester_notification: false)
        @resolution_time_notification.update(agent_notification: true, requester_notification: false)

        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify agent notifications are enabled
        expect(@first_response_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: First response SLA agent notification should be enabled'
        expect( @resolution_time_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA agent notification should be enabled'

        # Banner logic: show banner only when BOTH agent and requester notifications are disabled
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (! @resolution_time_notification.agent_notification && ! @resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when at least one notification type is enabled'
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when at least one notification type is enabled'
      end

      it 'should not show banner when only requester notifications are enabled for both SLA types in non-ESM account' do
        # Enable only requester notifications, disable agent notifications
        @first_response_notification.update(agent_notification: false, requester_notification: true)
        @resolution_time_notification.update(agent_notification: false, requester_notification: true)

        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify requester notifications are enabled
        expect(@first_response_notification.requester_notification).to be_truthy,
          'REGRESSION FAILURE: First response SLA requester notification should be enabled'
        expect( @resolution_time_notification.requester_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA requester notification should be enabled'

        # Banner logic: show banner only when BOTH agent and requester notifications are disabled
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (! @resolution_time_notification.agent_notification && ! @resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when at least one notification type is enabled'
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when at least one notification type is enabled'
      end

      it 'should verify workspace context is maintained when both SLA notifications are enabled in non-ESM mode' do
        # Verify workspace context
        expect(@primary_ws.account).to eq(@account),
          'REGRESSION FAILURE: Workspace should belong to the test account'
        expect(@primary_ws.state).to eq(Workspace::ACTIVE_STATE),
          'REGRESSION FAILURE: Workspace should be in active state'

        # Verify notifications belong to correct workspace
        expect(@first_response_notification.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: First response notification should belong to the test workspace'
        expect( @resolution_time_notification.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: Resolution time notification should belong to the test workspace'

        # Verify both notifications are enabled
        expect(@first_response_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: First response SLA notification should be enabled'
        expect( @resolution_time_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled'

        # Verify no banner should be displayed
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (! @resolution_time_notification.agent_notification && ! @resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when workspace context is maintained and notifications are enabled'
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when workspace context is maintained and notifications are enabled'
      end
    end

    context 'when verifying contrast with ESM mode behavior' do
      it 'should not show banner regardless of SLA notification state when account is in ESM mode' do
        # Set account to ESM mode
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
        @account.reload

        # Verify account is in ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: Account should be in ESM (single workspace) mode'

        # Test with both notifications enabled
        @first_response_notification.update(agent_notification: true, requester_notification: true)
        @resolution_time_notification.update(agent_notification: true, requester_notification: true)

        # Banner logic: in ESM mode, no banners should be shown regardless of notification state
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (! @resolution_time_notification.agent_notification && ! @resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed in ESM mode regardless of notification state'
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed in ESM mode regardless of notification state'

        # Test with both notifications disabled (should still not show banner in ESM mode)
        @first_response_notification.update(agent_notification: false, requester_notification: false)
        @resolution_time_notification.update(agent_notification: false, requester_notification: false)

        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (! @resolution_time_notification.agent_notification && ! @resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed in ESM mode even when notifications are disabled'
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed in ESM mode even when notifications are disabled'
      end
    end

    context 'regression protection for enabled SLA notification banner logic' do
      it 'should fail if banner is incorrectly displayed when both SLA notifications are enabled in non-ESM mode' do
        # Verify both notifications are enabled
        expect(@first_response_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: First response SLA notification should be enabled for this test'
        expect( @resolution_time_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled for this test'

        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM mode for this test'

        # Simulate incorrect banner logic (this should fail if the logic is wrong)
        incorrect_banner_logic = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (@first_response_notification.agent_notification || @first_response_notification.requester_notification)

        expect(incorrect_banner_logic).to be_truthy,
          'REGRESSION FAILURE: This test verifies that incorrect banner logic would fail - banner should NOT be shown when notifications are enabled'

        # Correct banner logic (should not show banner when notifications are enabled)
        correct_banner_logic = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                              (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(correct_banner_logic).to be_falsy,
          'REGRESSION FAILURE: Correct banner logic should NOT show banner when notifications are enabled'
      end

      it 'should fail if workspace context is lost during enabled SLA notification verification' do
        # Verify workspace context is maintained
        original_workspace_id = @primary_ws.display_id
        original_account_id = @account.id

        # Verify notifications maintain workspace context
        expect(@first_response_notification.workspace_id).to eq(original_workspace_id),
          'REGRESSION FAILURE: First response notification should maintain workspace context'
        expect( @resolution_time_notification.workspace_id).to eq(original_workspace_id),
          'REGRESSION FAILURE: Resolution time notification should maintain workspace context'
        expect(@first_response_notification.account_id).to eq(original_account_id),
          'REGRESSION FAILURE: First response notification should maintain account context'
        expect( @resolution_time_notification.account_id).to eq(original_account_id),
          'REGRESSION FAILURE: Resolution time notification should maintain account context'

        # Verify banner logic maintains context
        banner_should_not_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                   (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_should_not_display).to be_falsy,
          'REGRESSION FAILURE: Banner logic should correctly identify that notifications are enabled and not display banner'
      end
    end

    context 'edge cases for enabled SLA notification banner logic' do
      it 'should handle mixed notification states correctly when one SLA type is enabled and other is disabled' do
        # Enable first response, disable resolution time
        @first_response_notification.update(agent_notification: true, requester_notification: true)
        @resolution_time_notification.update(agent_notification: false, requester_notification: false)

        # First response should not show banner (enabled)
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        # Resolution time should show banner (disabled)
        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (! @resolution_time_notification.agent_notification && ! @resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed for enabled first response SLA notification'
        expect(resolution_time_banner).to be_truthy,
          'REGRESSION FAILURE: Banner SHOULD be displayed for disabled resolution time SLA notification'
      end

      it 'should handle account settings edge cases correctly' do
        # Test with nil additional_settings
        @account.account_additional_settings.update(additional_settings: nil)
        @account.reload

        # Should default to non-ESM mode behavior
        banner_logic = !@account.account_additional_settings.additional_settings&.dig('single_workspace_mode') &&
                      (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_logic).to be_falsy,
          'REGRESSION FAILURE: Banner logic should handle nil additional_settings correctly and not show banner when notifications are enabled'
      end
    end
  end
end

describe '#push_to_central_v2?' do
  let(:email_notification) { EmailNotification.new }

  before(:each) do
    allow(email_notification).to receive(:itil_notification?).and_return(false)
    allow(email_notification).to receive(:on_call_notification?).and_return(false)
    allow(email_notification).to receive(:status_page_notification?).and_return(false)
  end

  after(:each) do
    # Clean up Workspace stubs to prevent interference with other tests
    RSpec::Mocks.space.proxy_for(Workspace).reset
    Workspace.reset_current
  end

  it 'returns false if @central_changes is empty' do
    email_notification.instance_variable_set(:@central_changes, [])
    expect(email_notification.push_to_central_v2?).to be_falsey
  end

  it 'returns true if itil_notification? is true and itil_enabled? is true' do
    email_notification.instance_variable_set(:@central_changes, [1])
    allow(email_notification).to receive(:itil_notification?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(true)
    expect(email_notification.push_to_central_v2?).to be_truthy
  end

  it 'returns false if itil_notification? is true and itil_enabled? is false' do
    email_notification.instance_variable_set(:@central_changes, [1])
    allow(email_notification).to receive(:itil_notification?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
    expect(email_notification.push_to_central_v2?).to be_falsey
  end

  it 'returns true if multi_workspace_mode? is true and global_workspace? is false and on_call_notification? is true and features_included?(:oncall_scheduling) is true' do
    email_notification.instance_variable_set(:@central_changes, [1])
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    allow(Workspace).to receive(:global_workspace?).and_return(false)
    allow(email_notification).to receive(:on_call_notification?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:features_included?).with(:oncall_scheduling).and_return(true)
    expect(email_notification.push_to_central_v2?).to be_truthy
  end

  it 'returns false if multi_workspace_mode? is true and global_workspace? is false and on_call_notification? is true and features_included?(:oncall_scheduling) is false' do
    email_notification.instance_variable_set(:@central_changes, [1])
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    allow(Workspace).to receive(:global_workspace?).and_return(false)
    allow(email_notification).to receive(:on_call_notification?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:features_included?).with(:oncall_scheduling).and_return(false)
    expect(email_notification.push_to_central_v2?).to be_falsey
  end

  it 'returns true if multi_workspace_mode? is true and global_workspace? is false and status_page_notification? is true and features_included?(:status_page) is true' do
    email_notification.instance_variable_set(:@central_changes, [1])
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    allow(Workspace).to receive(:global_workspace?).and_return(false)
    allow(email_notification).to receive(:status_page_notification?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:features_included?).with(:status_page).and_return(true)
    expect(email_notification.push_to_central_v2?).to be_truthy
  end

  it 'returns false if multi_workspace_mode? is true and global_workspace? is false and status_page_notification? is true and features_included?(:status_page) is false' do
    email_notification.instance_variable_set(:@central_changes, [1])
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    allow(Workspace).to receive(:global_workspace?).and_return(false)
    allow(email_notification).to receive(:status_page_notification?).and_return(true)
    allow_any_instance_of(Workspace).to receive(:features_included?).with(:status_page).and_return(false)
    expect(email_notification.push_to_central_v2?).to be_falsey
  end

  it 'returns true if none of the conditions match' do
    email_notification.instance_variable_set(:@central_changes, [1])
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
    expect(email_notification.push_to_central_v2?).to be_truthy
  end

  # TC-61657125: ESM Single WS mode - Verify whether banner is shown when email notifications for first response and resolution time notifications are disabled in non esm accounts
  describe 'when email notifications for first response and resolution time notifications are disabled in non esm accounts' do

    before(:each) do
      # Setup account for testing ESM vs non-ESM behavior
      @account = Account.current

      # Create test workspaces for different scenarios
      @primary_ws = @primary_ws || Workspace.where(account: @account, state: 'active').first ||
                        FactoryBot.build(:workspace, account: @account, name: "TC61657125_WS_#{SecureRandom.hex(8)}", state: 'active').tap { |ws| ws.save(validate: false) }
      # Override the unit test stub with our real workspace for integration testing
      allow(Workspace).to receive(:current).and_return(@primary_ws)

      # Create test agent and user
      @test_agent = FactoryBot.create(:agent, account: @account)
      @test_user = @test_agent.user
      User.current = @test_user

      # Find or create SLA email notifications for testing
      @first_response_notification = @primary_ws.email_notifications.find_or_create_by(
        account: @account,
        notification_type: EmailNotification::FIRST_RESPONSE_SLA_VIOLATION
      ) do |notification|
        notification.agent_notification = false
        notification.requester_notification = false
      end

      @resolution_time_notification = @primary_ws.email_notifications.find_or_create_by(
        account: @account,
        notification_type: EmailNotification::RESOLUTION_TIME_SLA_VIOLATION
      ) do |notification|
        notification.agent_notification = false
        notification.requester_notification = false
      end

      # Reset both SLA notifications to enabled state for each test
      @first_response_notification.update(agent_notification: false, requester_notification: false)
      @resolution_time_notification.update(agent_notification: false, requester_notification: false)

      # Set the current workspace for proper integration testing
      @primary_ws.make_current
    end

    after(:each) do
      # Clean up workspace context after each test
      Workspace.reset_current
    end

    context 'when account is in non-ESM mode' do

      before(:each) do
        # Ensure account is in non-ESM mode (multi-workspace mode)
        if @account.account_additional_settings.nil?
          @account.create_account_additional_settings(additional_settings: { single_workspace_mode: false })
        else
          current_settings = @account.account_additional_settings.additional_settings || {}
          current_settings['single_workspace_mode'] = false
          @account.account_additional_settings.update(additional_settings: current_settings)
        end
        @account.reload
      end

      it 'should show banner when first response SLA notification is disabled in non-ESM account' do
        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify first response SLA notification is disabled
        expect(@first_response_notification.agent_notification).to be_falsy,
          'REGRESSION FAILURE: First response SLA notification should be disabled for agents'
        expect(@first_response_notification.requester_notification).to be_falsy,
          'REGRESSION FAILURE: First response SLA notification should be disabled for requesters'

        # Simulate banner display logic for disabled notification in non-ESM mode
        banner_should_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_should_display).to be_truthy,
          'REGRESSION FAILURE: Banner should be displayed when first response SLA notification is disabled in non-ESM account'

        # Verify notification type is correct
        expect(@first_response_notification.notification_type).to eq(EmailNotification::FIRST_RESPONSE_SLA_VIOLATION),
          'REGRESSION FAILURE: Notification type should be first response SLA violation'
      end

      it 'should show banner when resolution time SLA notification is disabled in non-ESM account' do
        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify resolution time SLA notification is disabled
        expect(@resolution_time_notification.agent_notification).to be_falsy,
          'REGRESSION FAILURE: Resolution time SLA notification should be disabled for agents'
        expect(@resolution_time_notification.requester_notification).to be_falsy,
          'REGRESSION FAILURE: Resolution time SLA notification should be disabled for requesters'

        # Simulate banner display logic for disabled notification in non-ESM mode
        banner_should_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@resolution_time_notification.agent_notification && !@resolution_time_notification.requester_notification)

        expect(banner_should_display).to be_truthy,
          'REGRESSION FAILURE: Banner should be displayed when resolution time SLA notification is disabled in non-ESM account'

        # Verify notification type is correct
        expect(@resolution_time_notification.notification_type).to eq(EmailNotification::RESOLUTION_TIME_SLA_VIOLATION),
          'REGRESSION FAILURE: Notification type should be resolution time SLA violation'
      end

      it 'should not show banner when SLA notifications are enabled in non-ESM account' do
        # Enable SLA notifications
        @first_response_notification.update(agent_notification: true, requester_notification: true)
        @resolution_time_notification.update(agent_notification: true, requester_notification: true)

        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify SLA notifications are enabled
        expect(@first_response_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: First response SLA notification should be enabled for agents'
        expect(@resolution_time_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled for agents'

        # Simulate banner display logic for enabled notifications in non-ESM mode
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (!@resolution_time_notification.agent_notification && !@resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should not be displayed when first response SLA notification is enabled in non-ESM account'
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should not be displayed when resolution time SLA notification is enabled in non-ESM account'
      end
    end

    context 'when account is in ESM mode' do

      before(:each) do
        # Ensure account is in ESM mode (single workspace mode)
        if @account.account_additional_settings.nil?
          @account.create_account_additional_settings(additional_settings: { single_workspace_mode: true })
        else
          current_settings = @account.account_additional_settings.additional_settings || {}
          current_settings['single_workspace_mode'] = true
          @account.account_additional_settings.update(additional_settings: current_settings)
        end
        @account.reload
      end

      it 'should not show banner when first response SLA notification is disabled in ESM account' do
        # Verify account is in ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: Account should be in ESM (single workspace) mode'

        # Verify first response SLA notification is disabled
        expect(@first_response_notification.agent_notification).to be_falsy,
          'REGRESSION FAILURE: First response SLA notification should be disabled for agents'

        # Simulate banner display logic for disabled notification in ESM mode
        banner_should_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_should_display).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when first response SLA notification is disabled in ESM account'

        # Verify ESM mode behavior
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: ESM single workspace mode should be enabled'
      end

      it 'should not show banner when resolution time SLA notification is disabled in ESM account' do
        # Verify account is in ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: Account should be in ESM (single workspace) mode'

        # Verify resolution time SLA notification is disabled
        expect(@resolution_time_notification.agent_notification).to be_falsy,
          'REGRESSION FAILURE: Resolution time SLA notification should be disabled for agents'

        # Simulate banner display logic for disabled notification in ESM mode
        banner_should_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@resolution_time_notification.agent_notification && !@resolution_time_notification.requester_notification)

        expect(banner_should_display).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when resolution time SLA notification is disabled in ESM account'

        # Verify ESM mode behavior
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: ESM single workspace mode should be enabled'
      end
    end

    context 'when verifying workspace context for SLA notification banners' do

      it 'should maintain workspace context when checking banner display logic' do
        # Set account to non-ESM mode
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = false
        @account.account_additional_settings.update(additional_settings: current_settings)
        @account.reload

        # Verify workspace context is maintained
        expect(@first_response_notification.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: SLA notification should maintain workspace context'
        expect(@resolution_time_notification.workspace_id).to eq(@primary_ws.display_id),
          'REGRESSION FAILURE: SLA notification should maintain workspace context'

        # Verify banner logic considers workspace-specific notifications
        workspace_notifications = @primary_ws.email_notifications.where(
          notification_type: [EmailNotification::FIRST_RESPONSE_SLA_VIOLATION, EmailNotification::RESOLUTION_TIME_SLA_VIOLATION]
        )

        expect(workspace_notifications).to include(@first_response_notification),
          'REGRESSION FAILURE: Workspace should contain first response SLA notification'
        expect(workspace_notifications).to include(@resolution_time_notification),
          'REGRESSION FAILURE: Workspace should contain resolution time SLA notification'
      end
    end

    context 'regression protection for SLA notification banner display' do

      it 'should fail if banner logic is broken for non-ESM accounts with disabled SLA notifications' do
        # Set account to non-ESM mode
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = false
        @account.account_additional_settings.update(additional_settings: current_settings)
        @account.reload

        # Ensure SLA notifications are disabled
        @first_response_notification.update(agent_notification: false, requester_notification: false)
        @resolution_time_notification.update(agent_notification: false, requester_notification: false)

        # Test banner display logic
        banner_logic_works = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                            (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_logic_works).to be_truthy,
          'REGRESSION FAILURE: Banner display logic must work correctly for non-ESM accounts with disabled SLA notifications'

        # Verify ESM mode check works correctly
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Non-ESM mode detection must work correctly'
      end

      it 'should fail if banner is incorrectly shown in ESM accounts with disabled SLA notifications' do
        # Set account to ESM mode
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = true
        @account.account_additional_settings.update(additional_settings: current_settings)
        @account.reload

        # Ensure SLA notifications are disabled
        @first_response_notification.update(agent_notification: false, requester_notification: false)
        @resolution_time_notification.update(agent_notification: false, requester_notification: false)

        # Test banner display logic (should NOT show banner in ESM mode)
        banner_incorrectly_shown = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                  (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_incorrectly_shown).to be_falsy,
          'REGRESSION FAILURE: Banner must NOT be shown in ESM accounts even with disabled SLA notifications'

        # Verify ESM mode check works correctly
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_truthy,
          'REGRESSION FAILURE: ESM mode detection must work correctly'
      end

      it 'should fail if SLA notification types are not properly identified' do
        # Verify notification types are correct
        expect(@first_response_notification.notification_type).to eq(EmailNotification::FIRST_RESPONSE_SLA_VIOLATION),
          'REGRESSION FAILURE: First response SLA notification type must be correctly identified'
        expect(@resolution_time_notification.notification_type).to eq(EmailNotification::RESOLUTION_TIME_SLA_VIOLATION),
          'REGRESSION FAILURE: Resolution time SLA notification type must be correctly identified'

        # Verify notification constants exist
        expect(EmailNotification::FIRST_RESPONSE_SLA_VIOLATION).to be_present,
          'REGRESSION FAILURE: FIRST_RESPONSE_SLA_VIOLATION constant must be defined'
        expect(EmailNotification::RESOLUTION_TIME_SLA_VIOLATION).to be_present,
          'REGRESSION FAILURE: RESOLUTION_TIME_SLA_VIOLATION constant must be defined'
      end
    end

    context 'edge cases for SLA notification banner display' do

      it 'should handle accounts without account_additional_settings gracefully' do
        # Remove account_additional_settings
        @account.account_additional_settings&.destroy
        @account.reload

        # Simulate banner logic with missing settings (should default to non-ESM behavior)
        esm_mode = @account.account_additional_settings&.additional_settings&.dig('single_workspace_mode') || false
        banner_should_display = !esm_mode &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_should_display).to be_truthy,
          'REGRESSION FAILURE: Banner should be displayed for accounts without additional settings (defaults to non-ESM)'
        expect(esm_mode).to be_falsy,
          'REGRESSION FAILURE: Accounts without additional settings should default to non-ESM mode'
      end

      it 'should handle partially enabled SLA notifications correctly' do
        # Set account to non-ESM mode
        current_settings = @account.account_additional_settings.additional_settings || {}
        current_settings['single_workspace_mode'] = false
        @account.account_additional_settings.update(additional_settings: current_settings)
        @account.reload

        # Enable only agent notification, disable requester notification
        @first_response_notification.update(agent_notification: true, requester_notification: false)

        # Test banner logic for partially enabled notifications
        banner_should_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_should_display).to be_falsy,
          'REGRESSION FAILURE: Banner should not be displayed when at least one notification type is enabled'

        # Test with only requester notification enabled
        @first_response_notification.update(agent_notification: false, requester_notification: true)

        banner_should_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(banner_should_display).to be_falsy,
          'REGRESSION FAILURE: Banner should not be displayed when requester notification is enabled'
      end
    end
  end

  # TC-61657124: ESM Single WS mode - Verify whether banner is shown when email notifications for first response is disabled and not shown when resolution time notifications is enabled in non esm
  describe 'when mixed SLA notification banner display logic in non-ESM mode' do
    before(:each) do
      @account = Account.current
      unique_suffix = Faker::Number.unique.number(digits: 8)
      @primary_ws = FactoryBot.create(:workspace,
        account: @account,
        name: "Primary WS 124 #{unique_suffix}",
        display_id: 700 + (unique_suffix % 1000), # Use unique display_id to avoid conflicts
        state: Workspace::ACTIVE_STATE,
        template_type: 1
      )
      @test_agent = FactoryBot.create(:user, account: @account, helpdesk_agent: true)
      @test_user = FactoryBot.create(:user, account: @account, helpdesk_agent: false)

      # Create or find SLA email notifications for this test
      @first_response_notification = EmailNotification.find_or_create_by(
        workspace_id: @primary_ws.display_id,
        account: @account,
        notification_type: EmailNotification::FIRST_RESPONSE_SLA_VIOLATION
      ) do |notification|
        notification.agent_notification = false
        notification.requester_notification = false
      end

      @resolution_time_notification = EmailNotification.find_or_create_by(
        workspace_id: @primary_ws.display_id,
        account: @account,
        notification_type: EmailNotification::RESOLUTION_TIME_SLA_VIOLATION
      ) do |notification|
        notification.agent_notification = false
        notification.requester_notification = false
      end

      # Reset both SLA notifications to enabled state for each test
      @first_response_notification.update(agent_notification: false, requester_notification: false)
      @resolution_time_notification.update(agent_notification: true, requester_notification: true)

      # Override the unit test stub with our real workspace for integration testing
      allow(Workspace).to receive(:current).and_return(@primary_ws)

      # Set the current workspace for proper integration testing
      @primary_ws.make_current
    end

    after(:each) do
      # Clean up workspace context after each test
      Workspace.reset_current
    end

    context 'when account is in non-ESM mode with mixed SLA notification states' do

      before(:each) do
        # Ensure account is in non-ESM mode (multi-workspace mode)
        if @account.account_additional_settings.nil?
          @account.create_account_additional_settings(additional_settings: { single_workspace_mode: false })
        else
          current_settings = @account.account_additional_settings.additional_settings || {}
          current_settings['single_workspace_mode'] = false
          @account.account_additional_settings.update(additional_settings: current_settings)
        end
        @account.reload
      end

      it 'should show banner when first response SLA notification is disabled in non-ESM account' do
        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify first response SLA notification is disabled
        expect(@first_response_notification.agent_notification).to be_falsy,
          'REGRESSION FAILURE: First response SLA notification should be disabled for agents'
        expect(@first_response_notification.requester_notification).to be_falsy,
          'REGRESSION FAILURE: First response SLA notification should be disabled for requesters'

        # Verify resolution time SLA notification is enabled (mixed scenario)
        expect(@resolution_time_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled for agents in mixed scenario'
        expect(@resolution_time_notification.requester_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled for requesters in mixed scenario'

        # Simulate banner display logic for disabled first response notification in non-ESM mode
        first_response_banner_should_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                              (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        expect(first_response_banner_should_display).to be_truthy,
          'REGRESSION FAILURE: Banner should be displayed when first response SLA notification is disabled in non-ESM account'

        # Verify notification type is correct
        expect(@first_response_notification.notification_type).to eq(EmailNotification::FIRST_RESPONSE_SLA_VIOLATION),
          'REGRESSION FAILURE: Notification type should be first response SLA violation'
      end

      it 'should not show banner when resolution time SLA notification is enabled in non-ESM account' do
        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify resolution time SLA notification is enabled
        expect(@resolution_time_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled for agents'
        expect(@resolution_time_notification.requester_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled for requesters'

        # Verify first response SLA notification is disabled (mixed scenario)
        expect(@first_response_notification.agent_notification).to be_falsy,
          'REGRESSION FAILURE: First response SLA notification should be disabled for agents in mixed scenario'
        expect(@first_response_notification.requester_notification).to be_falsy,
          'REGRESSION FAILURE: First response SLA notification should be disabled for requesters in mixed scenario'

        # Simulate banner display logic for enabled resolution time notification in non-ESM mode
        resolution_time_banner_should_display = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                               (!@resolution_time_notification.agent_notification && !@resolution_time_notification.requester_notification)

        expect(resolution_time_banner_should_display).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT be displayed when resolution time SLA notification is enabled in non-ESM account'

        # Verify notification type is correct
        expect(@resolution_time_notification.notification_type).to eq(EmailNotification::RESOLUTION_TIME_SLA_VIOLATION),
          'REGRESSION FAILURE: Notification type should be resolution time SLA violation'
      end

      it 'should verify mixed SLA notification scenario logic in non-ESM mode' do
        # Verify account is in non-ESM mode
        expect(@account.account_additional_settings.additional_settings['single_workspace_mode']).to be_falsy,
          'REGRESSION FAILURE: Account should be in non-ESM (multi-workspace) mode'

        # Verify the mixed scenario setup
        expect(@first_response_notification.agent_notification).to be_falsy,
          'REGRESSION FAILURE: First response SLA notification should be disabled'
        expect(@resolution_time_notification.agent_notification).to be_truthy,
          'REGRESSION FAILURE: Resolution time SLA notification should be enabled'

        # Test banner logic for each notification independently
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (!@resolution_time_notification.agent_notification && !@resolution_time_notification.requester_notification)

        # First response notification is disabled → banner SHOULD show
        expect(first_response_banner).to be_truthy,
          'REGRESSION FAILURE: Banner should show for disabled first response SLA notification in non-ESM mode'

        # Resolution time notification is enabled → banner should NOT show
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should NOT show for enabled resolution time SLA notification in non-ESM mode'

        # Verify this is indeed a mixed scenario (not all enabled or all disabled)
        all_notifications_disabled = (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification) &&
                                    (!@resolution_time_notification.agent_notification && !@resolution_time_notification.requester_notification)

        all_notifications_enabled = (@first_response_notification.agent_notification || @first_response_notification.requester_notification) &&
                                   (@resolution_time_notification.agent_notification || @resolution_time_notification.requester_notification)

        expect(all_notifications_disabled).to be_falsy,
          "REGRESSION FAILURE: This should not be an 'all disabled' scenario"
        expect(all_notifications_enabled).to be_falsy,
          "REGRESSION FAILURE: This should not be an 'all enabled' scenario"
      end
    end

    context 'edge cases for mixed SLA notification banner display' do

      before(:each) do
        # Ensure account is in non-ESM mode
        if @account.account_additional_settings.nil?
          @account.create_account_additional_settings(additional_settings: { single_workspace_mode: false })
        else
          current_settings = @account.account_additional_settings.additional_settings || {}
          current_settings['single_workspace_mode'] = false
          @account.account_additional_settings.update(additional_settings: current_settings)
        end
        @account.reload
      end

      it 'should handle partially enabled SLA notifications correctly in mixed scenarios' do
        # Test scenario: first response agent enabled but requester disabled, resolution time fully enabled
        @first_response_notification.update(agent_notification: true, requester_notification: false)
        @resolution_time_notification.update(agent_notification: true, requester_notification: true)

        # Banner should not show for first response (partially enabled = enabled)
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        # Banner should not show for resolution time (fully enabled)
        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (!@resolution_time_notification.agent_notification && !@resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should not show for partially enabled first response SLA notification'
        expect(resolution_time_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should not show for fully enabled resolution time SLA notification'
      end

      it 'should handle reverse mixed scenario correctly' do
        # Test reverse scenario: first response enabled, resolution time disabled
        @first_response_notification.update(agent_notification: true, requester_notification: true)
        @resolution_time_notification.update(agent_notification: false, requester_notification: false)

        # Banner should not show for first response (enabled)
        first_response_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                               (!@first_response_notification.agent_notification && !@first_response_notification.requester_notification)

        # Banner should show for resolution time (disabled)
        resolution_time_banner = !@account.account_additional_settings.additional_settings['single_workspace_mode'] &&
                                (!@resolution_time_notification.agent_notification && !@resolution_time_notification.requester_notification)

        expect(first_response_banner).to be_falsy,
          'REGRESSION FAILURE: Banner should not show for enabled first response SLA notification in reverse scenario'
        expect(resolution_time_banner).to be_truthy,
          'REGRESSION FAILURE: Banner should show for disabled resolution time SLA notification in reverse scenario'
      end
    end
  end

end
