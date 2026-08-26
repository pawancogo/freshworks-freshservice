# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/slack_helper'

RSpec.describe Ocs::Slack::DmScopePreview::NotifyTestUser, type: :serviceobject do
  include TicketHelper
  include Ocs::SlackHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  before do
    @agent.make_current
  end

  describe 'Slack preview notification integration tests' do
    # Preview notifications don't require actual tickets - using dummy data
    let(:test_user) { add_test_agent(@account) }
    let(:dummy_ticket_display_id) { 12345 }  # Dummy ticket ID for preview testing

    let(:slack_test_created_params) do
      {
        ticket_display_id: dummy_ticket_display_id,
        notify_to: [{ user_id: test_user.id, notification_log_id: SecureRandom.hex, type: :agent }],
        template: 'ticket_created_notification',
        channel_type: 'slack'
      }
    end

    let(:slack_test_updated_params) do
      {
        ticket_display_id: dummy_ticket_display_id,
        action_id: 'acknowledge',
        performer_id: @agent.id,
        template: 'ticket_updated_notification',
        channel_type: 'slack'
      }
    end

    describe '#notify_users_on_ticket_update' do
      context 'when user_obj is blank' do
        let(:params_with_invalid_performer) do
          slack_test_updated_params.merge({
            performer_id: 99999  # Non-existent user ID
          })
        end

        it 'should return early when user_obj is blank' do
          notify_test_user = described_class.new(params_with_invalid_performer)

          # Verify that users[params[:performer_id]] returns a blank object
          user_obj = notify_test_user.send(:users)[99999]
          expect(user_obj).to be_blank

          # Mock the message_ticket_update method to ensure it's not called after return
          expect(notify_test_user).not_to receive(:message_ticket_update)

          # Line 10: return if user_obj.blank?
          # Since user_obj is blank, method should return early
          result = notify_test_user.send(:notify_users_on_ticket_update)
          expect(result).to be_nil  # Method returns nil due to early return on line 10
        end

        it 'should return early when performer_id is nil' do
          params_with_nil_performer = slack_test_updated_params.merge({
            performer_id: nil
          })

          notify_test_user = described_class.new(params_with_nil_performer)

          # Verify that users[nil] returns a blank object
          user_obj = notify_test_user.send(:users)[nil]
          expect(user_obj).to be_blank

          # Mock the message_ticket_update method to ensure it's not called after return
          expect(notify_test_user).not_to receive(:message_ticket_update)

          # Line 10: return if user_obj.blank?
          # Since user_obj is blank, method should return early
          result = notify_test_user.send(:notify_users_on_ticket_update)
          expect(result).to be_nil  # Method returns nil due to early return on line 10
        end

        it 'should return early when performer_id is empty string' do
          params_with_empty_performer = slack_test_updated_params.merge({
            performer_id: ''
          })

          notify_test_user = described_class.new(params_with_empty_performer)

          # Verify that users[''] returns a blank object
          user_obj = notify_test_user.send(:users)['']
          expect(user_obj).to be_blank

          # Mock the message_ticket_update method to ensure it's not called after return
          expect(notify_test_user).not_to receive(:message_ticket_update)

          # Line 10: return if user_obj.blank?
          # Since user_obj is blank, method should return early
          result = notify_test_user.send(:notify_users_on_ticket_update)
          expect(result).to be_nil  # Method returns nil due to early return on line 10
        end

        it 'should return early when performer_id is zero' do
          params_with_zero_performer = slack_test_updated_params.merge({
            performer_id: 0
          })

          notify_test_user = described_class.new(params_with_zero_performer)

          # Verify that users[0] returns a blank object
          user_obj = notify_test_user.send(:users)[0]
          expect(user_obj).to be_blank

          # Mock the message_ticket_update method to ensure it's not called after return
          expect(notify_test_user).not_to receive(:message_ticket_update)

          # Line 10: return if user_obj.blank?
          # Since user_obj is blank, method should return early
          result = notify_test_user.send(:notify_users_on_ticket_update)
          expect(result).to be_nil  # Method returns nil due to early return on line 10
        end

        it 'should skip notification when performer user has been deleted' do
          # Create a user and then mark as deleted
          deleted_user = add_test_agent(@account)
          deleted_user[:email] = 'xyz@gmail.com'
          deleted_user[:deleted] = true
          deleted_user.save!(validate: false)

          params_with_deleted_performer = slack_test_updated_params.merge({
            performer_id: deleted_user.id
          })

          notify_test_user = described_class.new(params_with_deleted_performer)

          # The users query should exclude deleted users, preventing notification
          result = notify_test_user.send(:notify_users_on_ticket_update)
          expect(result).to be_nil
        end
      end

      context 'when user_obj is present' do
        it 'should NOT return early when user_obj is present' do
          notify_test_user = described_class.new(slack_test_updated_params)

          # Verify that users[params[:performer_id]] returns a non-blank object
          user_obj = notify_test_user.send(:users)[@agent.id]
          expect(user_obj).to be_present
          expect(user_obj).not_to be_blank

          # Mock the message_ticket_update method to verify it gets called
          expect(notify_test_user).to receive(:message_ticket_update).with(@agent).once.and_return(true)

          # Line 10: return if user_obj.blank?
          # Since user_obj is NOT blank, condition is false and method should continue
          result = notify_test_user.send(:notify_users_on_ticket_update)
          expect(result).to be_truthy  # Method continues and calls message_ticket_update
        end
      end
    end

    describe '#ticket_created_call integration' do
      it 'should complete full slack test notification flow for ticket created' do
        notify_test_user = described_class.new(slack_test_created_params)
        user_obj = test_user
        notifier = slack_test_created_params[:notify_to].first

        # Mock the message creation
        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketCreated).to receive(:call).once.and_return(true)

        result = notify_test_user.ticket_created_call(user_obj, notifier)
        expect(result).to be_truthy
      end
    end

    describe '#ticket_updated_notification integration' do
      it 'should complete full slack test notification flow for ticket updated' do
        notify_test_user = described_class.new(slack_test_updated_params)

        # Mock the notify_users_on_ticket_update method
        expect(notify_test_user).to receive(:notify_users_on_ticket_update).once.and_return(true)

        result = notify_test_user.ticket_updated_notification
        expect(result).to be_truthy
      end
    end

    describe 'preview notification context' do
      context 'when used in preview notification flow' do
        let(:preview_params) do
          {
            ticket_display_id: dummy_ticket_display_id,
            action_id: 'acknowledge',
            performer_id: @agent.id,
            template: 'ticket_updated_notification',
            channel_type: 'slack',
            notification_type: 'preview'
          }
        end

        it 'should handle preview notification when performer user does not exist' do
          preview_params_with_invalid_performer = preview_params.merge({
            performer_id: 88888  # Another non-existent user ID
          })

          notify_test_user = described_class.new(preview_params_with_invalid_performer)

          # Should return early when user is not found in preview context
          result = notify_test_user.send(:notify_users_on_ticket_update)
          expect(result).to be_nil
        end

        it 'should work correctly in preview notification context with valid user' do
          notify_test_user = described_class.new(preview_params)

          # Mock the message_ticket_update method
          expect(notify_test_user).to receive(:message_ticket_update).with(@agent).once.and_return(true)

          result = notify_test_user.send(:notify_users_on_ticket_update)
          expect(result).to be_truthy
        end
      end
    end

    describe '#user_ids method' do
      it 'should return performer_id for ticket updated template' do
        notify_test_user = described_class.new(slack_test_updated_params)
        expect(notify_test_user.send(:user_ids)).to eq([@agent.id])
      end

      it 'should return notify_to user_ids for ticket created template' do
        notify_test_user = described_class.new(slack_test_created_params)
        expected_ids = slack_test_created_params[:notify_to].collect { |i| i[:user_id] }
        expect(notify_test_user.send(:user_ids)).to eq(expected_ids)
      end
    end

    describe '#ticket_created_template method' do
      it 'should return true for ticket_created_notification template' do
        notify_test_user = described_class.new(slack_test_created_params)
        expect(notify_test_user.send(:ticket_created_template)).to be true
      end

      it 'should return false for ticket_updated_notification template' do
        notify_test_user = described_class.new(slack_test_updated_params)
        expect(notify_test_user.send(:ticket_created_template)).to be false
      end
    end
  end

  describe 'error handling and edge cases in Slack preview notifications' do
    # Using dummy ticket ID since preview notifications don't need real tickets
    let(:dummy_ticket_id_for_errors) { 67890 }  # Another dummy ticket ID for error tests

    context 'when handling various invalid performer scenarios' do
      it 'should gracefully handle empty string performer_id' do
        params_with_empty_performer = {
          ticket_display_id: dummy_ticket_id_for_errors,
          action_id: 'acknowledge',
          performer_id: '',  # Empty string
          template: 'ticket_updated_notification',
          channel_type: 'slack'
        }

        notify_test_user = described_class.new(params_with_empty_performer)

        # Should return early without processing when performer_id is empty string
        result = notify_test_user.send(:notify_users_on_ticket_update)
        expect(result).to be_nil
      end

      it 'should gracefully handle zero performer_id' do
        params_with_zero_performer = {
          ticket_display_id: dummy_ticket_id_for_errors,
          action_id: 'acknowledge',
          performer_id: 0,  # Zero ID (typically invalid)
          template: 'ticket_updated_notification',
          channel_type: 'slack'
        }

        notify_test_user = described_class.new(params_with_zero_performer)

        # Should return early when performer_id is zero (invalid)
        result = notify_test_user.send(:notify_users_on_ticket_update)
        expect(result).to be_nil
      end

      it 'should skip notification for inactive performer users' do
        # Create an inactive user
        inactive_user = add_test_agent(@account)
        inactive_user.active = false
        inactive_user.save!(validate: false)

        params_with_inactive_performer = {
          ticket_display_id: dummy_ticket_id_for_errors,
          action_id: 'acknowledge',
          performer_id: inactive_user.id,
          template: 'ticket_updated_notification',
          channel_type: 'slack'
        }

        notify_test_user = described_class.new(params_with_inactive_performer)

        # The users query filters for active(true), so inactive user should be excluded
        result = notify_test_user.send(:notify_users_on_ticket_update)
        expect(result).to be_nil
      end
    end
  end
end
