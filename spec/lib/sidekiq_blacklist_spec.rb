# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SidekiqBlacklist do
  let(:msg) { { 'ori_que' => 'queue1', 'queue' => 'queue2' } }

  describe '.enabled?' do
    context 'size of the msg is greater than 256kb' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', bg_blacklists: ['queue5']))
        allow(CloudWrapper::Sqs).to receive(:send_message) do |_cloud_provider, payload|
          raise CloudWrapper::Sqs::InvalidParameterValue, "Message must be shorter than 262144 bytes" if (payload[:message_body].size / 1024) > 256 # Greater than 256kb
        end
      end

      it 'returns true when ori_que is in bg_blacklists' do
        msg = { 'ori_que' => 'queue5', 'queue' => 'queue5', "payload": [SecureRandom.alphanumeric(362144)] }
        expect(SidekiqBlacklist.enabled?(msg)).to be(true)
      end
    end
  end

  describe '.account_shoryuken_enabled?' do
    context 'when Account.current is nil' do
      before do
        allow(Account).to receive(:current).and_return(nil)
      end

      it 'returns false' do
        expect(SidekiqBlacklist.account_shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(false)
      end
    end

    context 'when Account.current exists and the settings include ori_que or queue' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', bg_blacklists: ['queue1']))
      end

      it 'returns true when ori_que is in bg_blacklists' do
        expect(SidekiqBlacklist.account_shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(true)
      end

      it 'returns true when queue is in bg_blacklists' do
        allow(Account).to receive(:current).and_return(double('Account', bg_blacklists: ['queue2']))
        expect(SidekiqBlacklist.account_shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(true)
      end
    end

    context 'when Account.current exists and the settings do not include ori_que or queue' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', bg_blacklists: ['queue3']))
      end

      it 'returns false' do
        expect(SidekiqBlacklist.account_shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(false)
      end
    end
  end

  describe '.global_shoryuken_enabled?' do
    context 'when the ori_que is in the shoryuken queues' do
      before do
        BaseRedis.sadd(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, 'queue1')
        BaseRedis.sadd(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, 'queue3')
      end

      it 'returns true' do
        expect(SidekiqBlacklist.global_shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(true)
      end
    end

    context 'when the queue is in the shoryuken queues' do
      before do
        BaseRedis.sadd(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, 'queue1')
        BaseRedis.sadd(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, 'queue2')
      end

      it 'returns true' do
        expect(SidekiqBlacklist.global_shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(true)
      end
    end

    context 'when neither ori_que nor queue is in the shoryuken queues' do
      before do
        BaseRedis.sadd(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, 'queue3')
        BaseRedis.sadd(Redis::RedisKeys::BG_SHORYUKEN_QUEUES, 'queue4')
      end

      it 'returns false' do
        expect(SidekiqBlacklist.global_shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(false)
      end
    end
  end
  describe '.shoryuken_enabled?' do
    context 'when global_shoryuken_enabled? returns true' do
      before do
        allow(SidekiqBlacklist).to receive(:global_shoryuken_enabled?).and_return(true)
      end

      it 'returns true' do
        expect(SidekiqBlacklist.shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(true)
      end
    end

    context 'when account_shoryuken_enabled? returns true' do
      before do
        allow(SidekiqBlacklist).to receive(:global_shoryuken_enabled?).and_return(false)
        allow(SidekiqBlacklist).to receive(:account_shoryuken_enabled?).and_return(true)
      end

      it 'returns true' do
        expect(SidekiqBlacklist.shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(true)
      end
    end

    context 'when both global_shoryuken_enabled? and account_shoryuken_enabled? return false' do
      before do
        allow(SidekiqBlacklist).to receive(:global_shoryuken_enabled?).and_return(false)
        allow(SidekiqBlacklist).to receive(:account_shoryuken_enabled?).and_return(false)
      end

      it 'returns false' do
        expect(SidekiqBlacklist.shoryuken_enabled?(msg['ori_que'], msg['queue'])).to be(false)
      end
    end
  end

  class SecondLevelWorker < BaseWorker
    sidekiq_options queue: :dummy
    def perform(args)
      puts "nothing"
    end
  end

  class DummyWorker < BaseWorker
    sidekiq_options queue: :dummy
    def perform(args)
      SidekiqWorker.enqueue(SecondLevelWorker, {})
    end
  end

  describe 'SidekiqBlacklist' do
    it 'should process job in migration queue, when migration queue enabled' do
      allow(SidekiqBlacklist).to receive(:global_or_tenant_slow_queue?)
      msg = {"args" => [{"account_id": @account.id}] }
      Middleware::Sidekiq::Server::BelongsToAccount.new.call(DummyWorker, msg, 'dummy') { puts "test" }
      # SidekiqWorker.enqueue(DummyWorker, {"account_id" => @account.id})
      expect(SidekiqBlacklist).to have_received(:global_or_tenant_slow_queue?)
    end
  end
end
