# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Ocs::Channel::DmScope::NotifyUsers, type: :serviceobject do
  let(:params) do
    {
      ticket_display_id: '12345',
      template: 'ticket_created_notification',
      channel_type: 1,
      notify_to: [
        {
          user_id: 1,
          type: 'primary',
          shift_name: 'Test Shift',
          notification_log_id: 'log_123'
        }
      ]
    }.deep_dup
  end

  let(:notify_users) { described_class.new(params) }

  describe '#ticket_created_message' do
    it 'should return Message::TicketCreated class' do
      result = notify_users.send(:ticket_created_message)
      expect(result).to eq(Ocs::Channel::DmScope::Message::TicketCreated)
    end

    it 'should return a class that responds to new' do
      message_class = notify_users.send(:ticket_created_message)
      expect(message_class).to respond_to(:new)
    end

    it 'should return the correct class type' do
      message_class = notify_users.send(:ticket_created_message)
      expect(message_class.ancestors).to include(Class)
    end
  end

  describe '#ticket_updated_message' do
    it 'should return Message::TicketUpdated class' do
      result = notify_users.send(:ticket_updated_message)
      expect(result).to eq(Ocs::Channel::DmScope::Message::TicketUpdated)
    end

    it 'should return a class that responds to new' do
      message_class = notify_users.send(:ticket_updated_message)
      expect(message_class).to respond_to(:new)
    end

    it 'should return the correct class type' do
      message_class = notify_users.send(:ticket_updated_message)
      expect(message_class.ancestors).to include(Class)
    end
  end

  describe 'message class integration' do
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
  end

  describe 'method consistency' do
    it 'should always return the same class for ticket_created_message' do
      result1 = notify_users.send(:ticket_created_message)
      result2 = notify_users.send(:ticket_created_message)
      expect(result1).to be(result2)
    end

    it 'should always return the same class for ticket_updated_message' do
      result1 = notify_users.send(:ticket_updated_message)
      result2 = notify_users.send(:ticket_updated_message)
      expect(result1).to be(result2)
    end

    it 'should return different classes for created vs updated' do
      created_class = notify_users.send(:ticket_created_message)
      updated_class = notify_users.send(:ticket_updated_message)
      expect(created_class).not_to eq(updated_class)
    end
  end
end
