# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Services::TestingConfigService, type: :unit do
  let(:account) { Account.current }
  let(:channel_type) { 'support_portal' }
  let(:channel_instance_id) { '29' }
  let(:ai_agent_id) { 42 }

  let(:service) do
    described_class.new(
      channel_type: channel_type,
      channel_instance_id: channel_instance_id,
      ai_agent_id: ai_agent_id
    )
  end

  before do
    account.make_current
  end

  describe '#initialize' do
    it 'sets account from Account.current' do
      expect(service.instance_variable_get(:@account)).to eq(account)
    end

    it 'sets channel_type as string' do
      expect(service.instance_variable_get(:@channel_type)).to eq('support_portal')
    end

    it 'sets channel_instance_id as string' do
      expect(service.instance_variable_get(:@channel_instance_id)).to eq('29')
    end

    it 'sets ai_agent_id' do
      expect(service.instance_variable_get(:@ai_agent_id)).to eq(42)
    end

    context 'with symbol channel_type' do
      let(:service) do
        described_class.new(
          channel_type: :support_portal,
          channel_instance_id: 'P123',
          ai_agent_id: 1
        )
      end

      it 'converts to string' do
        expect(service.instance_variable_get(:@channel_type)).to eq('support_portal')
      end
    end

    context 'when channel_instance_id is a symbol' do
      let(:service) do
        described_class.new(
          channel_type: 'slack',
          channel_instance_id: :T09ABCDEF,
          ai_agent_id: nil
        )
      end

      it 'coerces channel_instance_id to string' do
        expect(service.instance_variable_get(:@channel_instance_id)).to eq('T09ABCDEF')
      end
    end

    context 'when ai_agent_id is omitted' do
      let(:service) do
        described_class.new(channel_type: channel_type, channel_instance_id: channel_instance_id)
      end

      it 'defaults ai_agent_id to nil' do
        expect(service.instance_variable_get(:@ai_agent_id)).to be_nil
      end
    end
  end

  describe '#clear_cache' do
    it 'calls AiAgentChannelMapping.clear_active_agent_channel_instance_mapping_from_cache' do
      expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache).with(
        account.id,
        channel_type,
        channel_instance_id
      )
      service.clear_cache
    end
  end

  def stub_channel_mapping(mapping)
    allow(AiAgentChannelMapping).to receive(:active_agent_channel_instance_mapping_from_cache)
      .with(account.id, channel_type, channel_instance_id)
      .and_return(mapping)
  end

  describe '#testing_mode_enabled?' do
    context 'when there is no active mapping in cache' do
      before { stub_channel_mapping(nil) }

      it 'returns false' do
        expect(service.testing_mode_enabled?).to be(false)
      end
    end

    context 'when mapping exists' do
      let(:mapping) do
        double(
          'AiAgentChannelMapping',
          additional_settings: {
            testing_mode: testing_mode_flag
          }
        )
      end

      before { stub_channel_mapping(mapping) }

      context 'when additional_settings testing_mode is true' do
        let(:testing_mode_flag) { true }

        it 'returns true' do
          expect(service.testing_mode_enabled?).to be(true)
        end
      end

      context 'when additional_settings testing_mode is not true' do
        let(:testing_mode_flag) { false }

        it 'returns false' do
          expect(service.testing_mode_enabled?).to be(false)
        end
      end
    end
  end

  describe '#user_in_testing_group?' do
    let(:user_id) { 101 }
    let(:mapping) do
      double(
        'AiAgentChannelMapping',
        additional_settings: {
          testing_mode: testing_mode_flag,
          testing_group: { users: testing_users }
        }
      )
    end

    before { stub_channel_mapping(mapping) }

    context 'when testing_mode_enabled? is false' do
      let(:testing_mode_flag) { false }
      let(:testing_users) { [101] }

      it 'returns false without reading users' do
        expect(service.user_in_testing_group?(user_id)).to be(false)
      end
    end

    context 'when testing_mode is enabled' do
      let(:testing_mode_flag) { true }

      context 'when users list includes the id' do
        let(:testing_users) { ['202', 101, '303'] }

        it 'returns true' do
          expect(service.user_in_testing_group?(101)).to be(true)
          expect(service.user_in_testing_group?('101')).to be(true)
        end
      end

      context 'when users list is empty' do
        let(:testing_users) { [] }

        it 'returns false' do
          expect(service.user_in_testing_group?(user_id)).to be(false)
        end
      end

      context 'when testing_group is nil' do
        let(:mapping) do
          double(
            'AiAgentChannelMapping',
            additional_settings: {
              testing_mode: true,
              testing_group: nil
            }
          )
        end

        it 'treats users as empty' do
          expect(service.user_in_testing_group?(user_id)).to be(false)
        end
      end
    end
  end

  describe '#channel_in_testing_group?' do
    let(:channel_id) { 'C-abc' }
    let(:mapping) do
      double(
        'AiAgentChannelMapping',
        additional_settings: {
          testing_mode: testing_mode_flag,
          testing_group: testing_group
        }
      )
    end

    before { stub_channel_mapping(mapping) }

    context 'when testing_mode_enabled? is false' do
      let(:testing_mode_flag) { false }
      let(:testing_group) { { channel_id: 'C-abc' } }

      it 'returns false' do
        expect(service.channel_in_testing_group?(channel_id)).to be(false)
      end
    end

    context 'when testing_mode is enabled' do
      let(:testing_mode_flag) { true }

      context 'when stored channel_id is nil' do
        let(:testing_group) { { channels: [{ 'id' => nil }] } }

        it 'returns false' do
          expect(service.channel_in_testing_group?(channel_id)).to be(false)
        end
      end

      context 'when testing_group is nil' do
        let(:testing_group) { nil }

        it 'returns false' do
          expect(service.channel_in_testing_group?(channel_id)).to be(false)
        end
      end

      context 'when testing_group has channel_id explicitly nil' do
        let(:testing_group) { { channel_id: nil } }

        it 'returns false when channels payload is missing' do
          expect(service.channel_in_testing_group?(channel_id)).to be(false)
        end
      end

      context 'when testing_group has nil channels' do
        let(:testing_group) { { channels: nil } }

        it 'returns false' do
          expect(service.channel_in_testing_group?(channel_id)).to be(false)
        end
      end

      context 'when stored channel_id matches' do
        # Implementation uses first_channel&.dig('id') (JSON-style string keys).
        let(:testing_group) { { channels: [{ 'id' => 12_345 }] } }

        it 'returns true when string forms match' do
          expect(service.channel_in_testing_group?(12_345)).to be(true)
          expect(service.channel_in_testing_group?('12345')).to be(true)
        end
      end

      context 'when first channel row is nil (safe navigation on first_channel)' do
        let(:testing_group) { { channels: [nil] } }

        it 'returns false' do
          expect(service.channel_in_testing_group?(channel_id)).to be(false)
        end
      end

      context 'when stored channel_id does not match' do
        let(:testing_group) { { channels: [{ 'id' => 'other' }] } }

        it 'returns false' do
          expect(service.channel_in_testing_group?(channel_id)).to be(false)
        end
      end
    end
  end

  describe '#disable_testing_mode' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'clears active agent channel mapping cache for this channel' do
      expect(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache).with(
        account.id,
        channel_type,
        channel_instance_id
      )
      service.disable_testing_mode
    end

    it 'cancels activation reminder' do
      allow(AiAgentChannelMapping).to receive(:clear_active_agent_channel_instance_mapping_from_cache)
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(method: 'deque_job')
      )
      service.disable_testing_mode
    end
  end

  describe '#set_activation_reminder' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'enqueues KairosScheduler with correct parameters' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(
          method: 'enque_job',
          partition: KairosWrapper::LOW_RPM
        )
      )
      service.set_activation_reminder
    end

    it 'includes correct webhook params' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(
          webhook_params: hash_including(
            account_id: account.id,
            channel_instance_id: '29',
            ai_agent_id: 42,
            to_invoke: 'ai_agent_activation_reminder',
            platform: 'support_portal'
          )
        )
      )
      service.set_activation_reminder
    end

    it 'generates correct reminder_id' do
      expected_id = "ai_agent-support_portal-29-1-#{account.id}"
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(id: expected_id)
      )
      service.set_activation_reminder(1)
    end

    context 'with different reminder_count' do
      it 'uses reminder_count in id' do
        expected_id = "ai_agent-support_portal-29-3-#{account.id}"
        expect(SidekiqWorker).to receive(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(id: expected_id)
        )
        service.set_activation_reminder(3)
      end
    end

    it 'sets scheduled_time to 15 days from now' do
      frozen = Time.utc(2025, 3, 10, 14, 30, 0)
      allow(Time).to receive(:current).and_return(frozen)
      expected_iso = (frozen + 15.days).iso8601

      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(scheduled_time: expected_iso)
      )
      service.set_activation_reminder
    end
  end

  describe '#cancel_activation_reminder' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'enqueues KairosScheduler with deque_job method' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(method: 'deque_job')
      )
      service.cancel_activation_reminder
    end

    it 'uses correct cancellation_id pattern' do
      expected_id = "ai_agent-support_portal-29-*-#{account.id}"
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(id: expected_id)
      )
      service.cancel_activation_reminder
    end

    it 'includes correct webhook params' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        hash_including(
          webhook_params: { to_invoke: 'ai_agent_activation_reminder' }
        )
      )
      service.cancel_activation_reminder
    end
  end
end
