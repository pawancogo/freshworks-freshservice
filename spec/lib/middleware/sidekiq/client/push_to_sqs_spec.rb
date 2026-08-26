# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Middleware::Sidekiq::Client::PushToSqs, type: :service do
  let(:payload) { {'args' => [{'key' => SecureRandom.hex(10)}] } }
  let(:worker) { double('Worker') }
  let(:queue) { 'default' }
  let(:redis_pool) { double('RedisPool') }
  let(:msg) { { 'class' => 'TestWorker', 'jid' => '12345', 'belongs_to_account' => true } }

  it 'Should enqueue jobs to shoryuken if redis circuit breaker is set' do
    allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIDEKIQ_REDIS_CIRCUIT_BREAKER).and_return(true)
    expect(::Shoryuken::LoadBalancedWorker).to receive(:enqueue)
    expect(described_class.new.call(BaseWorker, payload, 'workflow_trial', nil) { true }).to be_nil
  end

  it 'Should not enqueue jobs to shoryuken if redis circuit breaker is not set' do
    yielded = false
    allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::SIDEKIQ_REDIS_CIRCUIT_BREAKER).and_return(false)
    expect(described_class.new.call(BaseWorker, payload, 'workflow_trial', nil) { yielded = true }).to be true
    expect(yielded).to be true
  end

  context 'when shoryuken is enabled for the message' do
    before do
      allow(::SidekiqBlacklist).to receive(:shoryuken_enabled?).and_return(true)
      allow(::Shoryuken::LoadBalancedWorker).to receive(:enqueue)
    end
    it 'enqueues the job with Shoryuken' do
      subject.call(worker, msg, queue, redis_pool)
      expect(::Shoryuken::LoadBalancedWorker).to have_received(:enqueue).with(msg)
    end
  end

  context 'when the message is not blacklisted and shoryuken is not enabled' do
    before do
      allow(::SidekiqBlacklist).to receive(:enabled?).and_return(false)
      allow(::SidekiqBlacklist).to receive(:shoryuken_enabled?).and_return(false)
    end
    it 'yields to the block' do
      expect { |b| subject.call(worker, msg, queue, redis_pool, &b) }.to yield_control
    end
  end
end
