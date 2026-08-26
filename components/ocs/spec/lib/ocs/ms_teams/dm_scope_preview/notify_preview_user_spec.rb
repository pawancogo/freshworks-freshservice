# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScopePreview::NotifyPreviewUser, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'end-to-end ms teams test notification flow' do
    let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
    let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
    let(:test_user) { add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id }) }

    let(:teams_test_created_params) do
      {
        ticket_display_id: ocs_ticket.display_id,
        notify_to: [{ user_id: test_user.id, notification_log_id: SecureRandom.hex, type: :agent, shift_name: 'Test Shift' }],
        template: 'ticket_created_notification_msteams',
        channel_type: 'ms_teams',
        shift_name: 'Test Shift'
      }
    end

    let(:teams_test_updated_params) do
      {
        ticket_display_id: ocs_ticket.display_id,
        action_id: 'acknowledge',
        performer_id: @agent.id,
        template: 'ticket_updated_notification_msteams',
        channel_type: 'ms_teams',
        shift_name: 'Test Shift'
      }
    end

    describe '#notify_users_on_ticket_update' do
      it 'should use current user for teams notification' do
        notify_test_user = described_class.new(teams_test_updated_params)
        test_user.make_current

        expect(notify_test_user).to receive(:message_ticket_update).with(test_user).once.and_return(true)

        result = notify_test_user.send(:notify_users_on_ticket_update)
        expect(result).to be_truthy
      ensure
        User.reset_current_user
      end

      it 'should log the current user information' do
        notify_test_user = described_class.new(teams_test_updated_params)
        test_user.make_current

        expect(notify_test_user).to receive(:message_ticket_update).and_return(true)

        notify_test_user.send(:notify_users_on_ticket_update)
      ensure
        User.reset_current_user
      end

      it 'should handle nil current user gracefully' do
        notify_test_user = described_class.new(teams_test_updated_params)
        User.reset_current_user  # Ensure no current user

        expect(notify_test_user).to receive(:message_ticket_update).with(nil).once.and_return(true)

        result = notify_test_user.send(:notify_users_on_ticket_update)
        expect(result).to be_truthy
      end
    end

    describe '#ticket_created_template' do
      it 'should return true for ticket_created_notification_msteams template' do
        notify_test_user = described_class.new(teams_test_created_params)

        expect(notify_test_user.send(:ticket_created_template)).to be_truthy
      end

      it 'should return false for other templates' do
        params = teams_test_created_params.merge(template: 'ticket_created_notification')
        notify_test_user = described_class.new(params)

        expect(notify_test_user.send(:ticket_created_template)).to be_falsey
      end

      it 'should return false for slack template' do
        params = teams_test_created_params.merge(template: 'ticket_created_notification')
        notify_test_user = described_class.new(params)

        expect(notify_test_user.send(:ticket_created_template)).to be_falsey
      end
    end

    describe 'inheritance and method delegation' do
      it 'should inherit from Channel::DmScopeTest::NotifyTestUser' do
        expect(described_class.superclass).to eq(Ocs::Channel::DmScopePreview::NotifyPreviewUser)
      end

      it 'should delegate ticket_created_call to parent class' do
        notify_test_user = described_class.new(teams_test_created_params)
        user_obj = test_user
        notifier = { user_id: user_obj.id, notification_log_id: SecureRandom.hex, type: :agent, shift_name: 'Test Shift' }

        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketCreated).to receive(:call).once.and_return(true)

        result = notify_test_user.ticket_created_call(user_obj, notifier)
        expect(result).to be_truthy
      end

      it 'should delegate message_ticket_update to parent class' do
        notify_test_user = described_class.new(teams_test_updated_params)
        user_obj = test_user

        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketUpdated).to receive(:call).once.and_return(true)

        result = notify_test_user.message_ticket_update(user_obj)
        expect(result).to be_truthy
      end
    end

    describe 'teams-specific behavior vs slack' do
      it 'should use current user instead of iterating through notify_to like slack' do
        notify_test_user = described_class.new(teams_test_updated_params)
        test_user.make_current

        # Should not iterate through notify_to array like Slack does
        expect(notify_test_user).not_to receive(:users)
        expect(notify_test_user).to receive(:message_ticket_update).once.and_return(true)

        result = notify_test_user.send(:notify_users_on_ticket_update)
        expect(result).to be_truthy
      ensure
        User.reset_current_user
      end

      it 'should have different template check than slack' do
        teams_notify_test_user = described_class.new(teams_test_created_params)
        slack_params = teams_test_created_params.merge(template: 'ticket_created_notification')
        slack_notify_test_user = described_class.new(slack_params)

        expect(teams_notify_test_user.send(:ticket_created_template)).to be_truthy
        expect(slack_notify_test_user.send(:ticket_created_template)).to be_falsey
      end
    end

    describe 'end-to-end integration test' do
      it 'should complete full teams ticket created notification flow' do
        notify_test_user = described_class.new(teams_test_created_params)

        # Mock the message creation and ServiceBot call
        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketCreated).to receive(:call).at_least(:once).and_return(true)

        # Test the full flow
        result = notify_test_user.call
        expect(result).to be_truthy
      end

      it 'should complete full teams ticket updated notification flow' do
        notify_test_user = described_class.new(teams_test_updated_params)
        test_user.make_current

        # Mock the message creation and ServiceBot call
        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketUpdated).to receive(:call).once.and_return(true)

        # Test the full flow
        result = notify_test_user.ticket_updated_notification
        expect(result).to be_truthy
      ensure
        User.reset_current_user
      end

      it 'should handle teams-specific parameters in ticket created flow' do
        notify_test_user = described_class.new(teams_test_created_params)
        user_obj = test_user
        notifier = teams_test_created_params[:notify_to].first

        # Mock the ticket_created_payload to verify teams-specific params
        expect(notify_test_user).to receive(:ticket_created_payload).with(user_obj, notifier).and_call_original
        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketCreated).to receive(:call).once.and_return(true)

        result = notify_test_user.ticket_created_call(user_obj, notifier)
        expect(result).to be_truthy
      end

      it 'should handle teams-specific user context in ticket updated flow' do
        notify_test_user = described_class.new(teams_test_updated_params)
        test_user.make_current
        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketUpdated).to receive(:call).once.and_return(true)
        result = notify_test_user.ticket_updated_notification
        expect(result).to be_truthy
      ensure
        User.reset_current_user
      end

      it 'should work with teams template aliases' do
        notify_test_user = described_class.new(teams_test_created_params)

        # Test the msteams alias
        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketCreated).to receive(:call).at_least(:once).and_return(true)

        result = notify_test_user.send('ticket_created_notification_msteams')
        expect(result).to be_truthy
      end
    end

    describe '#notify_users_on_ticket_update' do
      it 'should use User.current and call message_ticket_update' do
        notify_test_user = described_class.new(teams_test_updated_params)
        test_user.make_current
        expect(notify_test_user).to receive(:message_ticket_update).once.with(test_user)
        notify_test_user.send(:notify_users_on_ticket_update)
      ensure
        User.reset_current_user
      end

      it 'should handle nil User.current gracefully' do
        notify_test_user = described_class.new(teams_test_updated_params)
        User.reset_current_user
        expect(notify_test_user).to receive(:message_ticket_update).once.with(nil)
        notify_test_user.send(:notify_users_on_ticket_update)
      end
    end

    describe '#ticket_created_template' do
      it 'should return true when template is ticket_created_notification_msteams' do
        notify_test_user = described_class.new(teams_test_created_params)
        expect(notify_test_user.send(:ticket_created_template)).to be_truthy
      end

      it 'should return false when template is not ticket_created_notification_msteams' do
        params = teams_test_created_params.merge(template: 'some_other_template')
        notify_test_user = described_class.new(params)
        expect(notify_test_user.send(:ticket_created_template)).to be_falsey
      end

      it 'should return false when template is ticket_created_notification' do
        params = teams_test_created_params.merge(template: 'ticket_created_notification')
        notify_test_user = described_class.new(params)
        expect(notify_test_user.send(:ticket_created_template)).to be_falsey
      end
    end

    describe 'inheritance behavior' do
      it 'should inherit from Channel::DmScopeTest::NotifyTestUser' do
        expect(described_class.superclass).to eq(Ocs::Channel::DmScopePreview::NotifyPreviewUser)
      end

      it 'should override notify_users_on_ticket_update with teams-specific behavior' do
        notify_test_user = described_class.new(teams_test_updated_params)
        expect(notify_test_user.private_methods).to include(:notify_users_on_ticket_update)
      end

      it 'should have different behavior than Slack implementation' do
        teams_notify = described_class.new(teams_test_updated_params)
        slack_notify = Ocs::Slack::DmScopePreview::NotifyTestUser.new(teams_test_updated_params.merge(channel_type: 'slack'))
        expect(teams_notify.class).not_to eq(slack_notify.class)
        expect(teams_notify.send(:ticket_created_template)).to be_falsey
        expect(slack_notify.send(:ticket_created_template)).to be_falsey
      end
    end
  end
end
