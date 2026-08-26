# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::MessageDeliveredHandler::Notification do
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

  subject { described_class.new(**params) }

  describe '#save_thread_id' do
    it 'calls ServicebotThread.create with correct parameters' do
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      params[:params][:item][:reference_id] = "ticket:#{ticket.requester_id}:#{ticket.display_id}:ticket:dm"
      allow(ServicebotThread).to receive(:create)
      subject.call
      expect(ServicebotThread).to have_received(:create).with(
        user_id: params[:params][:item][:reference_id].split(":")[1],
        threadable: ServiceBot::MessageDeliveredHandler::Notification::THREADABLE_TYPE[params[:params][:item][:reference_id].split(":")[3]].find_by(display_id: params[:params][:item][:reference_id].split(":")[2]),
        channel: params[:params][:channel_type].downcase,
        thread_id: params[:params][:item][:ext_ch_msg_id],
        scope: 'dm_scope'
      )
    end
  end

  describe '#create data in servicebot_threads' do
    it 'persists the correct data' do
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      thread_params = { user_id: @agent.id, threadable: ticket, channel: 'slack', thread_id: '123abc', scope: 'dm_scope' }
      thread = ServicebotThread.create(thread_params)
      expect(thread.persisted?).to be true
      expect(thread.user_id).to eq(thread_params[:user_id])
      expect(thread.threadable).to eq(thread_params[:threadable])
      expect(thread.channel).to eq(thread_params[:channel])
      expect(thread.thread_id).to eq(thread_params[:thread_id])
      expect(thread.scope).to eq(thread_params[:scope])
    end
  end
end
