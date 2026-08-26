# frozen_string_literal: true

require 'spec_helper'

RSpec.describe CheckForgetUserLoad do
  setup :activate_authlogic

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :check_forget_user_load }

  describe 'Validate slow queue addition' do

    it 'should add account to slow queue' do
      account = Account.fetch_by_id(1)
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)
      account.account_additional_settings.additional_settings.delete(:sidekiq_slow)
      account.account_additional_settings.save

      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new([1], 200))
      CheckForgetUserLoad.perform_async({})
      CheckForgetUserLoad.drain

      slow_queues = account.account_additional_settings.additional_settings[:sidekiq_slow]
      expect(slow_queues).eql?(['forget_user'])
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)).to be(true)
    end

    it 'should not update slow queue and redis account slow_queue added manually' do
      account = Account.fetch_by_id(1)
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)
      settings = account.account_additional_settings.additional_settings
      settings.merge!({sidekiq_slow: %w(forget_user test_queue)})
      account.account_additional_settings.additional_settings = settings
      account.account_additional_settings.save!

      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new([1], 200))
      CheckForgetUserLoad.perform_async({})
      CheckForgetUserLoad.drain

      slow_queues = account.account_additional_settings.additional_settings[:sidekiq_slow]
      expect(slow_queues).eql?(['forget_user'])
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)).to be(false)
    end

    it 'should not add account to slow queue when lambda failed' do
      account = Account.fetch_by_id(1)
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)
      account.account_additional_settings.additional_settings.delete(:sidekiq_slow)
      account.account_additional_settings.save

      allow(CloudAdapter::Lambda).to receive(:invoke).and_raise(StandardError)
      CheckForgetUserLoad.perform_async({})
      CheckForgetUserLoad.drain

      slow_queues = account.account_additional_settings.additional_settings[:sidekiq_slow]
      expect(slow_queues).eql?(nil)
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)).to be(false)
    end

    it 'should not add account to slow queue when lambda response dont include account' do
      account = Account.fetch_by_id(1)
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)
      account.account_additional_settings.additional_settings.delete(:sidekiq_slow)
      account.account_additional_settings.save

      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new([2], 200))
      CheckForgetUserLoad.perform_async({})
      CheckForgetUserLoad.drain

      slow_queues = account.account_additional_settings.additional_settings[:sidekiq_slow]
      expect(slow_queues).eql?(nil)
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)).to be(false)
    end

    it 'should not add account to slow queue when shard selection failed with Standard Error' do
      account = Account.fetch_by_id(1)
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)
      account.account_additional_settings.additional_settings.delete(:sidekiq_slow)
      account.account_additional_settings.save

      allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new([1], 200))
      allow(Sharding).to receive(:admin_select_shard_of).and_raise(StandardError)
      CheckForgetUserLoad.perform_async({})
      CheckForgetUserLoad.drain

      slow_queues = account.account_additional_settings.additional_settings[:sidekiq_slow]
      expect(slow_queues).eql?(nil)
      expect(BaseRedis.sismember?(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, 1)).to be(false)
    end

  end

  class MockLambdaResponse
    attr_reader :status_code

    def initialize(file_content, status_code)
      @file_bytes = file_content
      @status_code = status_code
    end

    def payload
      Payload.new(@file_bytes)
    end

    class Payload
      def initialize(file_content)
        @file_bytes = file_content
      end
      def string
        { account_ids: @file_bytes }.to_json
      end
    end
  end
end
