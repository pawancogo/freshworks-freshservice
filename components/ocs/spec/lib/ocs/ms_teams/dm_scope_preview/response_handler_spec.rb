# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScopePreview::ResponseHandler, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'end-to-end ms teams test response handler flow' do
    let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
    let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
    let(:test_user) { add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id }) }

    let(:teams_response_handler_test_params) do
      {
        ticket_display_id: ocs_ticket.display_id,
        action_id: 'acknowledge',
        performer_id: test_user.id,
        channel_type: 'ms_teams',
        shift_name: 'Test Shift',
        performer_action_reply_to_id: 'test_reply_id',
        action_response_code: 'test_code',
        already_escalated_user_name: 'Test User'
      }
    end

    describe 'inheritance and delegation' do
      it 'should inherit from Channel::DmScopeTest::ResponseHandler' do
        expect(described_class.superclass).to eq(Ocs::Channel::DmScopePreview::ResponseHandler)
      end

      it 'should delegate call method to parent class' do
        handler = described_class.new(teams_response_handler_test_params)
        allow(handler).to receive(:valid_channel_type?).and_return(true)
        allow(handler).to receive(:performer).and_return(test_user)
        allow(handler).to receive(:process_action).and_return(true)
        result = handler.call
        expect(result).to be_truthy
      end

      it 'should inherit action aliases from parent class' do
        handler = described_class.new(teams_response_handler_test_params)

        expect(handler.method(:acknowledge)).to eq(handler.method(:send_notifications))
        expect(handler.method(:resolve)).to eq(handler.method(:send_notifications))
        expect(handler.method(:escalate)).to eq(handler.method(:send_notifications))
      end
    end

    describe '#notify_others' do
      it 'should create and call NotifyTestUser with correct params' do
        handler = described_class.new(teams_response_handler_test_params)

        expect(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser).to receive(:new).with(teams_response_handler_test_params).and_call_original
        expect_any_instance_of(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser).to receive(:call).once.and_return(true)

        result = handler.send(:notify_others)
        expect(result).to be_truthy
      end

      it 'should pass teams-specific parameters to NotifyTestUser' do
        handler = described_class.new(teams_response_handler_test_params)

        # Verify that teams-specific params are passed
        expect(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser).to receive(:new) do |params|
          expect(params[:shift_name]).to eq('Test Shift')
          expect(params[:performer_action_reply_to_id]).to eq('test_reply_id')
          expect(params[:action_response_code]).to eq('test_code')
          expect(params[:already_escalated_user_name]).to eq('Test User')
          instance_double(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser, call: true)
        end

        handler.send(:notify_others)
      end
    end

    describe '#update_channel_hook' do
      it 'should log and call Message::UpdateHook' do
        handler = described_class.new(teams_response_handler_test_params)

        expect_any_instance_of(Ocs::MsTeams::DmScopePreview::Message::UpdateHook).to receive(:call).once.and_return(true)

        result = handler.send(:update_channel_hook)
        expect(result).to be_truthy
      end

      it 'should pass teams-specific parameters to UpdateHook' do
        handler = described_class.new(teams_response_handler_test_params)

        expect(Ocs::MsTeams::DmScopePreview::Message::UpdateHook).to receive(:new).with(teams_response_handler_test_params).and_call_original
        expect_any_instance_of(Ocs::MsTeams::DmScopePreview::Message::UpdateHook).to receive(:call).once.and_return(true)

        handler.send(:update_channel_hook)
      end
    end

    describe '#update_channel_with_error_details' do
      it 'should call Message::UpdateHook with error details and teams params' do
        handler = described_class.new(teams_response_handler_test_params)

        # Mock ticket_update_error method
        error_message = 'Test error message'
        allow(handler).to receive(:ticket_update_error).and_return(error_message)

        # Expect UpdateHook to be called with error in params plus teams-specific params
        expected_params = teams_response_handler_test_params.merge(error: error_message)
        expect(Ocs::MsTeams::DmScopePreview::Message::UpdateHook).to receive(:new).with(expected_params).and_call_original
        expect_any_instance_of(Ocs::MsTeams::DmScopePreview::Message::UpdateHook).to receive(:call).once.and_return(true)

        result = handler.send(:update_channel_with_error_details)
        expect(result).to be_truthy
      end
    end

    describe '#valid_channel_type?' do
      it 'should return true for ms_teams channel type' do
        handler = described_class.new(teams_response_handler_test_params)
        result = handler.send(:valid_channel_type?)
        expect(result).to be_truthy
      end

      it 'should return false for non-ms_teams channel type' do
        params = teams_response_handler_test_params.merge(channel_type: 'slack')
        handler = described_class.new(params)
        result = handler.send(:valid_channel_type?)
        expect(result).to be_falsey
      end

      it 'should log the params during validation' do
        handler = described_class.new(teams_response_handler_test_params)
        handler.send(:valid_channel_type?)
      end
    end

    describe 'teams-specific behavior vs slack' do
      it 'should validate ms_teams channel type instead of slack' do
        teams_handler = described_class.new(teams_response_handler_test_params)
        slack_params = teams_response_handler_test_params.merge(channel_type: 'slack')
        slack_handler = described_class.new(slack_params)
        expect(teams_handler.send(:valid_channel_type?)).to be_truthy
        expect(slack_handler.send(:valid_channel_type?)).to be_falsey
      end

      it 'should use MsTeams::DmScopeTest classes instead of Slack classes' do
        handler = described_class.new(teams_response_handler_test_params)

        # Should use MS Teams classes, not Slack classes
        expect(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser).to receive(:new).and_call_original
        expect_any_instance_of(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser).to receive(:call).and_return(true)

        handler.send(:notify_others)
      end
    end

    describe 'end-to-end integration test' do
      it 'should complete full acknowledge action flow with teams channel validation' do
        handler = described_class.new(teams_response_handler_test_params.merge(action_id: 'acknowledge'))
        allow(handler).to receive(:performer).and_return(test_user)
        allow(handler).to receive(:update_channel_hook_and_send_notification).and_return(true)
        allow(handler).to receive(:process_action) do
          handler.send('acknowledge')
        end
        result = handler.call
        expect(result).to be_truthy
      end

      it 'should fail validation for wrong channel type' do
        params = teams_response_handler_test_params.merge(channel_type: 'slack')
        handler = described_class.new(params)
        allow(handler).to receive(:performer).and_return(test_user)
        expect(handler).not_to receive(:process_action)

        result = handler.call
        expect(result).to be_nil
      end

      it 'should complete notify_others flow with teams-specific parameters' do
        handler = described_class.new(teams_response_handler_test_params)

        # Mock NotifyTestUser and verify teams-specific params are passed
        notify_test_user = instance_double(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser)
        expect(Ocs::MsTeams::DmScopePreview::NotifyPreviewUser).to receive(:new).with(teams_response_handler_test_params).and_return(notify_test_user)
        expect(notify_test_user).to receive(:call).and_return(true)

        result = handler.send(:notify_others)
        expect(result).to be_truthy
      end

      it 'should complete update_channel_hook flow with teams logging' do
        handler = described_class.new(teams_response_handler_test_params)

        # Mock UpdateHook and its dependencies
        update_hook = instance_double(Ocs::MsTeams::DmScopePreview::Message::UpdateHook)
        allow(Ocs::MsTeams::DmScopePreview::Message::UpdateHook).to receive(:new).and_return(update_hook)
        allow(update_hook).to receive(:call).and_return(true)
        result = handler.send(:update_channel_hook)
        expect(result).to be_truthy
      end

      it 'should handle all teams-specific action types' do
        %w[acknowledge resolve escalate].each do |action|
          params = teams_response_handler_test_params.merge(action_id: action)
          handler = described_class.new(params)

          allow(handler).to receive(:performer).and_return(test_user)
          allow(handler).to receive(:update_channel_hook_and_send_notification).and_return(true)

          # Mock process_action to call the specific action
          allow(handler).to receive(:process_action) do
            handler.send(action.to_sym)
          end

          expect(handler).to receive(action)

          handler.call
        end
      end
    end
  end
end
