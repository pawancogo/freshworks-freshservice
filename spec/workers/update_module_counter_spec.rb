# frozen_string_literal: true
require 'spec_helper'

RSpec.describe UpdateModuleCounter do

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  before_all do
    Account.current.enable_user_api_offset_restriction!
  end

  it { is_expected.to be_processed_in :update_module_counter }

  it 'should increase user count' do
    curr_count = BaseRedis::SpamWatcher.get_key(Redis::RedisKeys.key(:account_user_counter, Account.current.id)).to_i
    UpdateModuleCounter.perform_async({module: 'user', action: 'incr'})
    UpdateModuleCounter.drain
    new_count = BaseRedis::SpamWatcher.get_key(Redis::RedisKeys.key(:account_user_counter, Account.current.id)).to_i
    expect(new_count).to be > curr_count
  end

  it 'should decrease user count' do
    curr_count = BaseRedis::SpamWatcher.get_key(Redis::RedisKeys.key(:account_user_counter, Account.current.id)).to_i
    UpdateModuleCounter.perform_async({module: 'user', action: 'decr'})
    UpdateModuleCounter.drain
    new_count = BaseRedis::SpamWatcher.get_key(Redis::RedisKeys.key(:account_user_counter, Account.current.id)).to_i
    expect(new_count).to be < curr_count
  end
end
