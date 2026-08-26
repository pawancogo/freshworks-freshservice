# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::EventHandlers::MessageDelivered do
  include TicketHelper
  let(:params) do
    {
      params: {
        "event": "MESSAGE_DELIVERED",
        "channel_type": "SLACK",
        "client": {
          "account_domain": "share-.freshttl.com",
          "account_id": "1"
        },
        "item": {
          "ext_ch_msg_id": "17107408.035229",
          "reference_id": "123abc"
        },
        "version": "channel"
      }
    }
  end

  subject { described_class.new(params) }

  describe '#call' do
    context 'when thread_id is blank' do
      it 'returns nil' do
        params[:params][:item][:ext_ch_msg_id] = nil
        expect(subject).not_to receive(:save_thread_id)
        subject.call
      end
    end

    context 'when reference_id is blank' do
      it 'returns nil' do
        params[:params][:item][:reference_id] = nil
        expect(subject).not_to receive(:save_thread_id)
        subject.call
      end
    end

    context 'when action type is SERVICEBOT_NOTIFICATION_THREAD' do
      it 'calls service bot notification thread class' do
        params[:params][:item][:reference_id] = "SERVICEBOT_NOTIFICATION_THREAD:123456"
        expect(ServiceBot::MessageDeliveredHandler::Notification).to receive(:new).with(params: params[:params]).and_return(double('SaveThreadId', call: 'success')).once
        subject.call
      end
    end

    context 'when action type is VA_SCOPE_SWITCH' do
      it 'calls context switch class' do
        params[:params][:item][:reference_id] = "VA_SCOPE_SWITCH:26858be1-1c8a-4ef2:7839866231326721014"
        expect(ServiceBot::MessageDeliveredHandler::ContextSwitch).to receive(:new).with(params: params[:params]).and_return(double('ContextSwitch', call: 'success')).once
        subject.call
      end
    end

    context 'when action type is other than VA_SCOPE_SWITCH and SERVICEBOT_NOTIFICATION_THREAD' do
      it 'returns nil' do
        params[:params][:item][:reference_id] = "unknown:123456"
        expect(subject.call).to be nil
      end
    end
  end
end
