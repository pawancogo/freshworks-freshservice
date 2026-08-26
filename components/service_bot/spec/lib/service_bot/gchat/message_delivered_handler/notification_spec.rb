# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::MessageDeliveredHandler::Notification, type: :unit do
  include TicketHelper

  let(:ticket) { create_ticket({ status: 2, requester_id: @agent.id }) }
  let(:reference_id) { "SERVICEBOT_NOTIFICATION_THREAD:#{ticket.requester_id}:#{ticket.display_id}:ticket:dm" }

  it 'persists ext_ch_thread_id as thread_id when present' do
    params = {
      channel_type: 'GCHAT',
      item: {
        ext_ch_thread_id: 'spaces/AAAA/threads/t1',
        ext_ch_msg_id: 'spaces/AAAA/messages/m1',
        reference_id: reference_id
      }
    }
    allow(ServicebotThread).to receive(:create)
    described_class.new(params: params).call
    expect(ServicebotThread).to have_received(:create).with(
      hash_including(
        thread_id: 'spaces/AAAA/threads/t1',
        channel: 'gchat'
      )
    )
  end

  it 'falls back to ext_ch_msg_id when ext_ch_thread_id is absent' do
    params = {
      channel_type: 'GCHAT',
      item: {
        ext_ch_msg_id: 'spaces/AAAA/messages/m1',
        reference_id: reference_id
      }
    }
    allow(ServicebotThread).to receive(:create)
    described_class.new(params: params).call
    expect(ServicebotThread).to have_received(:create).with(
      hash_including(thread_id: 'spaces/AAAA/messages/m1')
    )
  end

  it 'falls back to ext_ch_msg_id when ext_ch_thread_id is blank' do
    params = {
      channel_type: 'GCHAT',
      item: {
        ext_ch_thread_id: '',
        ext_ch_msg_id: 'spaces/AAAA/messages/m2',
        reference_id: reference_id
      }
    }
    allow(ServicebotThread).to receive(:create)
    described_class.new(params: params).call
    expect(ServicebotThread).to have_received(:create).with(
      hash_including(thread_id: 'spaces/AAAA/messages/m2')
    )
  end

  it 'handles string-keyed item hash via with_indifferent_access' do
    params = {
      channel_type: 'GCHAT',
      item: {
        'ext_ch_thread_id' => 'spaces/BBBB/threads/t2',
        'ext_ch_msg_id' => 'spaces/BBBB/messages/m3',
        'reference_id' => reference_id
      }
    }
    handler = described_class.new(params: params)
    expect(handler.send(:thread_id)).to eq('spaces/BBBB/threads/t2')
  end

  it 'returns nil thread_id when item is nil' do
    params = {
      channel_type: 'GCHAT',
      item: nil
    }
    handler = described_class.new(params: params)
    expect(handler.send(:thread_id)).to be_nil
  end

  it 'returns nil thread_id when both keys are absent' do
    params = {
      channel_type: 'GCHAT',
      item: {
        reference_id: reference_id
      }
    }
    handler = described_class.new(params: params)
    expect(handler.send(:thread_id)).to be_nil
  end
end
