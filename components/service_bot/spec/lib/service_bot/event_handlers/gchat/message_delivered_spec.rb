# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::EventHandlers::Gchat::MessageDelivered, type: :unit do
  let(:base_params) do
    {
      params: {
        'event' => 'MESSAGE_DELIVERED',
        'channel_type' => 'GCHAT',
        'client' => {
          'account_domain' => 'test.freshservice.com',
          'account_id' => '1'
        },
        'item' => {
          'ext_ch_msg_id' => 'msg_1234567890',
          'reference_id' => 'TYPING:abc123def456'
        },
        'version' => 'channel'
      }.with_indifferent_access
    }
  end

  subject { described_class.new(base_params) }

  describe '#call' do
    context 'when ext_ch_msg_id is blank for TYPING' do
      it 'returns without processing' do
        base_params[:params]['item']['ext_ch_msg_id'] = nil
        expect(ServiceBot::Gchat::MessageDeliveredHandler::Streaming).not_to receive(:new)
        subject.call
      end
    end

    context 'when reference_id is blank' do
      it 'returns without processing' do
        base_params[:params]['item']['reference_id'] = nil
        expect(ServiceBot::Gchat::MessageDeliveredHandler::Streaming).not_to receive(:new)
        subject.call
      end
    end

    context 'when action type is TYPING' do
      it 'delegates to the GChat Streaming subclass (which normalizes ext_ch_msg_id)' do
        streamer = instance_double(ServiceBot::Gchat::MessageDeliveredHandler::Streaming, call: true)
        expect(ServiceBot::Gchat::MessageDeliveredHandler::Streaming).to receive(:new).with(params: base_params[:params]).and_return(streamer)
        subject.call
      end
    end

    context 'when action type is SERVICEBOT_NOTIFICATION_THREAD' do
      let(:ref) { 'SERVICEBOT_NOTIFICATION_THREAD:1:19:ticket:dm' }

      it 'processes when ext_ch_thread_id is present (ext_ch_msg_id optional)' do
        base_params[:params][:item] = {
          ext_ch_thread_id: 'spaces/AAAA/threads/threadRoot',
          reference_id: ref
        }.with_indifferent_access
        notifier = instance_double(ServiceBot::Gchat::MessageDeliveredHandler::Notification, call: true)
        expect(ServiceBot::Gchat::MessageDeliveredHandler::Notification).to receive(:new).with(params: base_params[:params]).and_return(notifier)
        subject.call
      end

      it 'processes when only ext_ch_msg_id is present (legacy)' do
        base_params[:params][:item] = {
          ext_ch_msg_id: 'spaces/AAAA/messages/legacy',
          reference_id: ref
        }.with_indifferent_access
        notifier = instance_double(ServiceBot::Gchat::MessageDeliveredHandler::Notification, call: true)
        expect(ServiceBot::Gchat::MessageDeliveredHandler::Notification).to receive(:new).with(params: base_params[:params]).and_return(notifier)
        subject.call
      end
    end

    context 'when delivered_at timestamp is provided' do
      it 'processes TYPING delivery' do
        base_params[:params]['item']['delivered_at'] = '2026-02-02T08:15:00Z'
        expect { subject.call }.not_to raise_error
      end
    end

    context 'when action type is VA_SCOPE_SWITCH' do
      it 'delegates to ContextSwitch handler' do
        base_params[:params]['item']['reference_id'] = 'VA_SCOPE_SWITCH:switch123'
        handler = instance_double(ServiceBot::MessageDeliveredHandler::ContextSwitch, call: true)
        expect(ServiceBot::MessageDeliveredHandler::ContextSwitch).to receive(:new).with(params: base_params[:params]).and_return(handler)
        subject.call
      end
    end

    context 'when action type is unknown' do
      it 'returns nil without processing' do
        base_params[:params]['item']['reference_id'] = 'UNKNOWN_TYPE:abc'
        expect(ServiceBot::Gchat::MessageDeliveredHandler::Streaming).not_to receive(:new)
        subject.call
      end
    end

    context 'when item is blank' do
      it 'returns without processing' do
        base_params[:params]['item'] = nil
        expect(ServiceBot::Gchat::MessageDeliveredHandler::Streaming).not_to receive(:new)
        subject.call
      end
    end

    context 'when SERVICEBOT_NOTIFICATION_THREAD has neither thread_id nor msg_id' do
      it 'returns without processing' do
        base_params[:params][:item] = {
          reference_id: 'SERVICEBOT_NOTIFICATION_THREAD:1:19:ticket:dm'
        }.with_indifferent_access
        expect(ServiceBot::Gchat::MessageDeliveredHandler::Notification).not_to receive(:new)
        subject.call
      end
    end

    context 'when item does not respond to with_indifferent_access' do
      it 'still processes using the item as-is' do
        item = { ext_ch_msg_id: 'msg_plain', reference_id: 'TYPING:plain123' }
        item_without_indifferent = item.dup
        allow(item_without_indifferent).to receive(:respond_to?).and_call_original
        allow(item_without_indifferent).to receive(:respond_to?).with(:with_indifferent_access).and_return(false)
        base_params[:params][:item] = item_without_indifferent

        streamer = instance_double(ServiceBot::Gchat::MessageDeliveredHandler::Streaming, call: true)
        allow(ServiceBot::Gchat::MessageDeliveredHandler::Streaming).to receive(:new).and_return(streamer)
        expect { subject.call }.not_to raise_error
      end
    end
  end

  describe 'ACTIONS' do
    it 'maps TYPING to the GChat Streaming subclass (single-segment id normalization)' do
      expect(described_class::ACTIONS['TYPING']).to eq(ServiceBot::Gchat::MessageDeliveredHandler::Streaming)
    end

    it 'maps SERVICEBOT_NOTIFICATION_THREAD to Gchat Notification handler' do
      expect(described_class::ACTIONS['SERVICEBOT_NOTIFICATION_THREAD']).to eq(ServiceBot::Gchat::MessageDeliveredHandler::Notification)
    end

    it 'maps VA_SCOPE_SWITCH to ContextSwitch handler' do
      expect(described_class::ACTIONS['VA_SCOPE_SWITCH']).to eq(ServiceBot::MessageDeliveredHandler::ContextSwitch)
    end

    it 'supports indifferent access' do
      expect(described_class::ACTIONS[:TYPING]).to eq(described_class::ACTIONS['TYPING'])
    end
  end

  describe 'private methods' do
    describe '#reference_id' do
      it 'splits reference_id by colon' do
        result = subject.send(:reference_id)
        expect(result).to eq(%w[TYPING abc123def456])
      end

      it 'returns nil when reference_id is absent' do
        base_params[:params]['item']['reference_id'] = nil
        result = subject.send(:reference_id)
        expect(result).to be_nil
      end

      it 'is memoized' do
        first_call = subject.send(:reference_id)
        second_call = subject.send(:reference_id)
        expect(first_call).to equal(second_call)
      end
    end

    describe '#reference_id_type' do
      it 'returns the first segment of reference_id' do
        expect(subject.send(:reference_id_type)).to eq('TYPING')
      end

      it 'returns nil when reference_id is nil' do
        base_params[:params]['item']['reference_id'] = nil
        expect(subject.send(:reference_id_type)).to be_nil
      end
    end

    describe '#action_type' do
      it 'returns the handler class for the reference_id_type' do
        expect(subject.send(:action_type)).to eq(ServiceBot::Gchat::MessageDeliveredHandler::Streaming)
      end

      it 'returns nil for unknown reference_id_type' do
        base_params[:params]['item']['reference_id'] = 'UNKNOWN:xyz'
        expect(subject.send(:action_type)).to be_nil
      end
    end
  end
end
