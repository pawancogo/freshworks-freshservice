# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::EventHandlers::Msteams::MessageDelivered, type: :unit do
  let(:account) { instance_double(Account, id: 123) }
  let(:reference_id) { 'TYPING:ref-001' }
  let(:stream_id) { 'stream-xyz' }
  let(:params) { { channel_type: 'MS_TEAMS', item: { ext_ch_msg_id: stream_id, reference_id: reference_id } } }
  let(:input) { { params: params } }

  subject(:handler) { described_class.new(input) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(BaseRedis).to receive(:get_key).and_return(nil)
    allow(BaseRedis).to receive(:set_key_and_expiry)
  end

  describe '#call' do
    context 'when reference_id is VA_SCOPE_SWITCH' do
      let(:reference_id) { "VA_SCOPE_SWITCH:#{account.id}:26858be1-1c8a-4ef2" }

      it 'delegates to Msteams::MessageDeliveredHandler::ContextSwitch' do
        switcher = instance_double(ServiceBot::Msteams::MessageDeliveredHandler::ContextSwitch, call: true)
        expect(ServiceBot::Msteams::MessageDeliveredHandler::ContextSwitch).to receive(:new).with(params: hash_including(channel_type: 'MS_TEAMS')).and_return(switcher)
        handler.call
      end

      context 'when ext_ch_msg_id is absent' do
        let(:params) { { channel_type: 'MS_TEAMS', item: { ext_ch_msg_id: nil, reference_id: reference_id } } }

        it 'still delegates (delivery anchor is not required for MS Teams)' do
          switcher = instance_double(ServiceBot::Msteams::MessageDeliveredHandler::ContextSwitch, call: true)
          expect(ServiceBot::Msteams::MessageDeliveredHandler::ContextSwitch).to receive(:new).with(params: hash_including(channel_type: 'MS_TEAMS')).and_return(switcher)
          handler.call
        end
      end
    end

    context 'when reference_id is SERVICEBOT_NOTIFICATION_THREAD' do
      let(:reference_id) { "SERVICEBOT_NOTIFICATION_THREAD:123456:789:ticket:dm" }

      it 'does not delegate (MS Teams does not handle notification thread via MessageDelivered)' do
        expect(ServiceBot::MessageDeliveredHandler::Notification).not_to receive(:new)
        expect(ServiceBot::Msteams::MessageDeliveredHandler::ContextSwitch).not_to receive(:new)
        expect(BaseRedis).not_to have_received(:set_key_and_expiry)
        handler.call
      end
    end

    context 'when reference_id type is unknown' do
      let(:reference_id) { 'UNKNOWN:ref' }

      it 'does not set stream_id in redis or invoke delegated handlers' do
        expect(ServiceBot::Msteams::MessageDeliveredHandler::ContextSwitch).not_to receive(:new)
        expect(ServiceBot::MessageDeliveredHandler::Notification).not_to receive(:new)
        expect(BaseRedis).not_to have_received(:set_key_and_expiry)
        handler.call
      end
    end

    context 'when existing stream_id is already present' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('existing-stream-id')
      end

      it 'does not set stream_id in redis' do
        handler.call
        expect(BaseRedis).not_to have_received(:set_key_and_expiry)
      end
    end

    context 'when stream_id is blank' do
      let(:params) { { channel_type: 'MS_TEAMS', item: { ext_ch_msg_id: nil, reference_id: reference_id } } }

      it 'does not set stream_id in redis' do
        handler.call
        expect(BaseRedis).not_to have_received(:set_key_and_expiry)
      end
    end

    context 'when draft_key is blank (account or reference_id missing)' do
      let(:params) { { channel_type: 'MS_TEAMS', item: { ext_ch_msg_id: 'stream-xyz', reference_id: nil } } }

      it 'does not set stream_id in redis' do
        handler.call
        expect(BaseRedis).not_to have_received(:set_key_and_expiry)
      end
    end

    context 'when no existing stream_id and valid data present' do
      it 'sets stream_id in redis with expiry' do
        expected_key = Redis::RedisKeys::STREAM_ENTITY % { account_id: account.id, reference_id: reference_id }
        handler.call
        expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, stream_id, 3.minutes)
      end
    end

    context 'when existing stream_id is "INVALID"' do
      before do
        allow(BaseRedis).to receive(:get_key).and_return('INVALID')
      end

      it 'overwrites the existing stream_id in redis' do
        expected_key = Redis::RedisKeys::STREAM_ENTITY % { account_id: account.id, reference_id: reference_id }
        handler.call
        expect(BaseRedis).to have_received(:set_key_and_expiry).with(expected_key, stream_id, 3.minutes)
      end
    end
  end

  describe '#reference_id_type' do
    context 'when reference_id is nil' do
      let(:params) { { channel_type: 'MS_TEAMS', item: { ext_ch_msg_id: stream_id, reference_id: nil } } }

      it 'returns nil' do
        expect(handler.send(:reference_id_type)).to be_nil
      end
    end

    context 'when reference_id does not contain colon' do
      let(:params) { { channel_type: 'MS_TEAMS', item: { ext_ch_msg_id: stream_id, reference_id: 'TYPING_WITHOUT_COLON' } } }

      it 'returns the entire reference_id' do
        expect(handler.send(:reference_id_type)).to eq('TYPING_WITHOUT_COLON')
      end
    end

    context 'when reference_id contains colon' do
      let(:params) { { channel_type: 'MS_TEAMS', item: { ext_ch_msg_id: stream_id, reference_id: 'TYPING:ref-001' } } }

      it 'returns the part before the first colon' do
        expect(handler.send(:reference_id_type)).to eq('TYPING')
      end
    end

    context 'when reference_id contains multiple colons' do
      let(:params) { { channel_type: 'MS_TEAMS', item: { ext_ch_msg_id: stream_id, reference_id: 'TYPING:ref:001:extra' } } }

      it 'returns the part before the first colon' do
        expect(handler.send(:reference_id_type)).to eq('TYPING')
      end
    end
  end
end
