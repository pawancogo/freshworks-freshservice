# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/slack_helper'

RSpec.describe Ocs::Slack::DmScope::NotifyUsers, type: :serviceobject do
  include TicketHelper
  include Ocs::SlackHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'call' do
    let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
    let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
    let(:create_params_slack) { ticket_created_params_slack }
    let(:update_params_slack) { ticket_updated_params_slack(action_id: 'acknowledge', oncall_ticket: ocs_ticket) }

    it 'should post ticket created message successfully to specified users for slack' do
      expect_any_instance_of(Ocs::Slack::DmScope::NotifyUsers).to receive(:ticket_created_notification).and_return(true)
      obj = described_class.new(create_params_slack)
      expect(obj.send(:user_ids)).to match_array(create_params_slack[:notify_to].collect { |i| i[:user_id] })
      expect(obj.call).to be_truthy
    end

    it 'should post ticket updated message successfully to specified users for slack' do
      expect_any_instance_of(Ocs::Slack::DmScope::NotifyUsers).to receive(:ticket_updated_notification).and_return(true)
      obj = described_class.new(update_params_slack)
      expect(obj.send(:user_ids)).to match_array(update_params_slack[:notify_to])
      expect(obj.call).to be_truthy
    end
  end

  describe '#ticket_created_message' do
    let(:params) do
      {
        ticket_display_id: '12345',
        template: 'ticket_created_notification',
        channel_type: 1,
        notify_to: [{ user_id: 1, type: 'primary', shift_name: 'Test Shift' }]
      }
    end
    let(:notify_users) { described_class.new(params) }

    it 'should return Slack-specific Message::TicketCreated class' do
      result = notify_users.send(:ticket_created_message)
      expect(result).to eq(Ocs::Slack::DmScope::Message::TicketCreated)
    end

    it 'should return a class that responds to new' do
      message_class = notify_users.send(:ticket_created_message)
      expect(message_class).to respond_to(:new)
    end

    it 'should override parent class method' do
      parent_method = Ocs::Channel::DmScope::NotifyUsers.new(params).send(:ticket_created_message)
      slack_method = notify_users.send(:ticket_created_message)
      expect(slack_method).not_to eq(parent_method)
      expect(slack_method).to eq(Ocs::Slack::DmScope::Message::TicketCreated)
    end

    it 'should return the same class consistently' do
      result1 = notify_users.send(:ticket_created_message)
      result2 = notify_users.send(:ticket_created_message)
      expect(result1).to be(result2)
    end
  end

  describe '#ticket_updated_message' do
    let(:params) do
      {
        ticket_display_id: '12345',
        template: 'ticket_updated_notification',
        channel_type: 1,
        notify_to: [1, 2, 3]
      }
    end
    let(:notify_users) { described_class.new(params) }

    it 'should return Slack-specific Message::TicketUpdated class' do
      result = notify_users.send(:ticket_updated_message)
      expect(result).to eq(Ocs::Slack::DmScope::Message::TicketUpdated)
    end

    it 'should return a class that responds to new' do
      message_class = notify_users.send(:ticket_updated_message)
      expect(message_class).to respond_to(:new)
    end

    it 'should override parent class method' do
      parent_method = Ocs::Channel::DmScope::NotifyUsers.new(params).send(:ticket_updated_message)
      slack_method = notify_users.send(:ticket_updated_message)
      expect(slack_method).not_to eq(parent_method)
      expect(slack_method).to eq(Ocs::Slack::DmScope::Message::TicketUpdated)
    end

    it 'should return the same class consistently' do
      result1 = notify_users.send(:ticket_updated_message)
      result2 = notify_users.send(:ticket_updated_message)
      expect(result1).to be(result2)
    end
  end

  describe 'message class integration' do
    let(:params) do
      {
        ticket_display_id: '12345',
        template: 'ticket_created_notification',
        channel_type: 1,
        notify_to: [{ user_id: 1, type: 'primary', shift_name: 'Test Shift' }]
      }
    end
    let(:notify_users) { described_class.new(params) }

    context 'when using ticket_created_message' do
      it 'should be instantiable with proper payload and callback_meta' do
        message_class = notify_users.send(:ticket_created_message)
        payload = { test: 'payload' }
        callback_meta = { notification_log_id: 'test_id' }

        expect do
          message_class.new(payload: payload, callback_meta: callback_meta)
        end.not_to raise_error
      end
    end

    context 'when using ticket_updated_message' do
      it 'should be instantiable with proper payload' do
        message_class = notify_users.send(:ticket_updated_message)
        payload = { test: 'payload' }

        expect do
          message_class.new(payload: payload)
        end.not_to raise_error
      end
    end

    it 'should return different classes for created vs updated' do
      created_class = notify_users.send(:ticket_created_message)
      updated_class = notify_users.send(:ticket_updated_message)
      expect(created_class).not_to eq(updated_class)
    end
  end
end
