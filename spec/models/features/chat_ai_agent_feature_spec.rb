# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ChatAiAgentFeature, type: :feature do
  before(:each) do
    @account.features.chat_ai_agent.destroy if @account.features_included?(:chat_ai_agent)
    @account.features.reload
    @account.clear_account_features_cache
    @account.reload
  end

  describe '#allow_ai_agent_studio?' do
    it 'returns true when AI_AGENT_STUDIO Redis key exists and account is not MSP' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
      allow_any_instance_of(Account).to receive(:msp_account?).and_return(false)
      feature = described_class.new(account: @account)
      expect(feature.send(:allow_ai_agent_studio?)).to be true
    end

    it 'executes both conditions on line 13: account allow_ai_agent_studio? and !msp_account?' do
      redis_key = Redis::RedisKeys::AI_AGENT_STUDIO
      BaseRedis.set_key(redis_key, true)
      feature = described_class.new(account: @account)
      expect(feature.send(:allow_ai_agent_studio?)).to eq(!@account.msp_account?)
    ensure
      BaseRedis.remove_key(redis_key)
    end

    it 'returns false when AI_AGENT_STUDIO Redis key does not exist' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(false)
      feature = described_class.new(account: @account)
      expect(feature.send(:allow_ai_agent_studio?)).to be false
    end

    it 'returns false when account is MSP even if AI_AGENT_STUDIO Redis key exists' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
      allow_any_instance_of(Account).to receive(:msp_account?).and_return(true)
      feature = described_class.new(account: @account)
      expect(feature.send(:allow_ai_agent_studio?)).to be false
    end

    it 'short-circuits when account.allow_ai_agent_studio? is false (msp_account? not called)' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(false)
      feature = described_class.new(account: @account)
      allow(feature.account).to receive(:msp_account?).and_call_original
      result = feature.send(:allow_ai_agent_studio?)
      expect(result).to be false
      expect(feature.account).not_to have_received(:msp_account?)
    end

    it 'evaluates msp_account? when account.allow_ai_agent_studio? is true' do
      allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
      feature = described_class.new(account: @account)
      allow(feature.account).to receive(:msp_account?).and_return(false)
      result = feature.send(:allow_ai_agent_studio?)
      expect(result).to be true
      expect(feature.account).to have_received(:msp_account?)
    end
  end

  describe '#onboard_account_to_ai_agent_studio' do
    it 'enqueues AgentStudioAccountUpdateWorker via account' do
      allow(SidekiqWorker).to receive(:enqueue)
      feature = described_class.new(account: @account)
      feature.send(:onboard_account_to_ai_agent_studio)
      expect(SidekiqWorker).to have_received(:enqueue).with(AgentStudioAccountUpdateWorker, { account_id: @account.id })
    end
  end

  describe '#trigger_post_signup_callbacks' do
    context 'when allow_ai_agent_studio? is true' do
      it 'calls onboard_account_to_ai_agent_studio' do
        allow(SidekiqWorker).to receive(:enqueue)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_account?).and_return(false)
        feature = described_class.new(account: @account)
        feature.trigger_post_signup_callbacks
        expect(SidekiqWorker).to have_received(:enqueue).with(AgentStudioAccountUpdateWorker, { account_id: @account.id })
      end
    end

    context 'when allow_ai_agent_studio? is false' do
      it 'does not call onboard_account_to_ai_agent_studio when Redis key does not exist' do
        allow(SidekiqWorker).to receive(:enqueue)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(false)
        feature = described_class.new(account: @account)
        feature.trigger_post_signup_callbacks
        expect(SidekiqWorker).not_to have_received(:enqueue).with(AgentStudioAccountUpdateWorker, { account_id: @account.id })
      end

      it 'does not call onboard_account_to_ai_agent_studio when account is MSP' do
        allow(SidekiqWorker).to receive(:enqueue)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_account?).and_return(true)
        feature = described_class.new(account: @account)
        feature.trigger_post_signup_callbacks
        expect(SidekiqWorker).not_to have_received(:enqueue).with(AgentStudioAccountUpdateWorker, { account_id: @account.id })
      end
    end
  end

  describe 'after_create callback' do
    context 'when allow_ai_agent_studio? is true' do
      it 'enqueues AgentStudioAccountUpdateWorker on feature create' do
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
        allow(SidekiqWorker).to receive(:enqueue)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_account?).and_return(false)
        @account.features.chat_ai_agent.create
        expect(SidekiqWorker).to have_received(:enqueue).with(AgentStudioAccountUpdateWorker, { account_id: @account.id })
      end
    end

    context 'when allow_ai_agent_studio? is false' do
      it 'does not enqueue AgentStudioAccountUpdateWorker when Redis key does not exist' do
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
        allow(SidekiqWorker).to receive(:enqueue)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(false)
        @account.features.chat_ai_agent.create
        expect(SidekiqWorker).not_to have_received(:enqueue).with(AgentStudioAccountUpdateWorker, { account_id: @account.id })
      end

      it 'does not enqueue AgentStudioAccountUpdateWorker when account is MSP' do
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
        allow(SidekiqWorker).to receive(:enqueue)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::AI_AGENT_STUDIO).and_return(true)
        allow_any_instance_of(Account).to receive(:msp_account?).and_return(true)
        @account.features.chat_ai_agent.create
        expect(SidekiqWorker).not_to have_received(:enqueue).with(AgentStudioAccountUpdateWorker, { account_id: @account.id })
      end
    end
  end
end
