# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Message::Gchat::Default, type: :unit do
  let(:base_params) do
    {
      metadata: { source: scope, requestTag: 'req-tag-123' },
      client: { channel_unique_id: 'T029NCQJDAA', account_id: 1 },
      event: event,
      channel_type: 'GCHAT',
      channel_message_id: 'msg-500',
      channel_thread_id: 'thread-100',
      user_email: 'user@freshservice.com',
      message: 'Hello World',
      group_id: group_id
    }
  end
  let(:scope) { 'DM' }
  let(:event) { 'MESSAGE_RECEIVED' }
  let(:group_id) { nil }
  let(:handler) { described_class.new(params: base_params) }

  let(:dm_payload) { double('dm_payload') }
  let(:channel_payload) { double('channel_payload') }
  let(:payload_factory) do
    instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: dm_payload, channel_payload: channel_payload)
  end
  let(:post_message_instance) { instance_double(ServiceBot::Actions::PostMessage) }

  before do
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(payload_factory)
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_instance)
    allow(post_message_instance).to receive(:call).and_return(double(body: '{}'))
  end

  describe '#call' do
    context 'DM scope (group_id absent)' do
      let(:group_id) { nil }
      let(:event) { 'MESSAGE_RECEIVED' }

      it 'posts dm_payload via PostMessage' do
        handler.call

        expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: dm_payload)
        expect(post_message_instance).to have_received(:call)
      end
    end

    context 'group scope with APP_MENTION event' do
      let(:group_id) { 'grp-1234' }
      let(:event) { 'APP_MENTION' }

      it 'posts channel_payload via PostMessage' do
        handler.call

        expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: channel_payload)
        expect(post_message_instance).to have_received(:call)
      end
    end

    context 'group scope with MESSAGE_RECEIVED event (skip_notify)' do
      let(:group_id) { 'grp-1234' }
      let(:event) { 'MESSAGE_RECEIVED' }

      it 'skips posting and returns nil' do
        result = handler.call

        expect(result).to be_nil
        expect(ServiceBot::Actions::PostMessage).not_to have_received(:new)
      end
    end

    context 'group scope with non-MESSAGE_RECEIVED event' do
      let(:group_id) { 'grp-5678' }
      let(:event) { 'ADDED_TO_SPACE' }

      it 'posts channel_payload' do
        handler.call

        expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: channel_payload)
      end
    end
  end

  describe '#send(:template_params)' do
    it 'wraps the message param as a string' do
      result = handler.send(:template_params)
      expect(result).to eq({ message: 'Hello World' })
    end

    context 'when message is nil' do
      let(:base_params) { super().merge(message: nil) }

      it 'converts nil to empty string' do
        result = handler.send(:template_params)
        expect(result).to eq({ message: '' })
      end
    end
  end

  describe '#send(:group_scope?)' do
    context 'when group_id is present' do
      let(:group_id) { 'grp-1234' }

      it 'returns true' do
        expect(handler.send(:group_scope?)).to be true
      end
    end

    context 'when group_id is nil' do
      let(:group_id) { nil }

      it 'returns false' do
        expect(handler.send(:group_scope?)).to be false
      end
    end
  end

  describe '#send(:context)' do
    let(:group_id) { 'grp-999' }

    it 'builds the correct context hash' do
      result = handler.send(:context)

      expect(result).to eq({
        channel_message_id: 'msg-500',
        channel_thread_id: 'thread-100',
        realm_workspace_id: 'T029NCQJDAA',
        group_id: 'grp-999',
        user_email: 'user@freshservice.com',
        channel_type: 'gchat'
      })
    end

    context 'when optional params are missing' do
      let(:base_params) do
        {
          event: 'MESSAGE_RECEIVED',
          message: 'hi',
          client: {},
          group_id: nil
        }
      end

      it 'returns nil values for missing keys' do
        result = handler.send(:context)

        expect(result[:channel_message_id]).to be_nil
        expect(result[:channel_thread_id]).to be_nil
        expect(result[:realm_workspace_id]).to be_nil
        expect(result[:group_id]).to be_nil
        expect(result[:user_email]).to be_nil
        expect(result[:channel_type]).to eq('gchat')
      end
    end
  end

  describe '#send(:payload)' do
    it 'creates MessagePayloadFactory with correct arguments' do
      handler.send(:payload)

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: hash_including(channel_type: 'gchat'),
        template: :gchat_simple_message,
        template_params: { message: 'Hello World' }
      )
    end
  end

  describe '#send(:message_payload)' do
    context 'when DM scope' do
      let(:group_id) { nil }

      it 'returns dm_payload' do
        expect(handler.send(:message_payload)).to eq(dm_payload)
      end
    end

    context 'when group scope' do
      let(:group_id) { 'grp-1234' }

      it 'returns channel_payload' do
        expect(handler.send(:message_payload)).to eq(channel_payload)
      end
    end
  end
end
