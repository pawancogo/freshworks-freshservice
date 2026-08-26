# frozen_string_literal: true

RSpec.describe Asset::RedisManagedAssetsCount do
  include Redis::RedisKeys
  include Redis::OthersRedis

  before_all do
    @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
  end

  before do
    @account.make_current
    @account.reload
    remove_others_redis_key(@redis_key)
  end

  after do
    remove_others_redis_key(@redis_key)
  end

  it 'should set the total managed assets count and increment if redis key does not exist' do
    remove_others_redis_key(@redis_key)
    Asset::RedisManagedAssetsCount.compute(true, @account.itil_subscription.asset_limit)
    redis_value = get_others_redis_key(@redis_key)
    expect(redis_value).not_to be_nil
    expect(redis_value.to_i).to be_eql @account.itil_subscription.total_managed_assets.to_i + 1
  end

  it 'should increment the redis key' do
    set_others_redis_key(@redis_key, rand(1...10), false)
    prev_redis_value = get_others_redis_key(@redis_key).to_i
    Asset::RedisManagedAssetsCount.compute(true, @account.itil_subscription.asset_limit)
    redis_value = get_others_redis_key(@redis_key)
    expect(redis_value).not_to be_nil
    expect(redis_value.to_i).to be_eql prev_redis_value + 1
  end

  it 'should decrement the redis key' do
    set_others_redis_key(@redis_key, rand(1...10), false) # setting a positive value
    prev_redis_value = get_others_redis_key(@redis_key).to_i
    Asset::RedisManagedAssetsCount.compute(false, @account.itil_subscription.asset_limit)
    redis_value = get_others_redis_key(@redis_key)
    expect(redis_value).not_to be_nil
    expect(redis_value.to_i).to be_eql prev_redis_value - 1
  end

  it 'should not decrement the redis key to negative value' do
    set_others_redis_key(@redis_key, 0, false)
    Asset::RedisManagedAssetsCount.compute(false, @account.itil_subscription.asset_limit)
    redis_value = get_others_redis_key(@redis_key)
    expect(redis_value).to be_nil
  end

  it 'should not increment exceeding the given asset limit' do
    set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
    Asset::RedisManagedAssetsCount.compute(true, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT)
    expect(get_others_redis_key(@redis_key).to_i).to be_eql Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT
  end

  it 'should not retry indefinitely if the script is not loaded' do
    allow($redis_others).to receive(:evalsha).and_raise(Redis::BaseError.new('NOSCRIPT No matching script'))
    set_others_redis_key(@redis_key, rand(1...10), false)
    prev_redis_value = get_others_redis_key(@redis_key).to_i
    expect { Asset::RedisManagedAssetsCount.compute(true, true) }.to raise_error(ActiveRecord::Rollback)
    expect(get_others_redis_key(@redis_key).to_i).to be_eql prev_redis_value
  end

  context '#pricing v2' do
    before(:each) do
      @account.reload
      @account.make_current
      @account.enable_itam_asset_pricing_v2!

    end

    after(:each) do
      @account.reload
      @account.make_current
      @account.clear_itam_asset_pricing_v2!
    end

    it 'should set the total managed assets count and increment if redis key does not exist' do
      remove_others_redis_key(@redis_key)
      Asset::RedisManagedAssetsCount.compute_v2(true, @account.itil_subscription.asset_limit, '1.0')
      redis_value = get_others_redis_key(@redis_key)
      expect(redis_value).not_to be_nil
      expect(redis_value.to_i).to be_eql @account.itil_subscription.total_managed_assets.to_i + 1
    end

    it 'should increment the redis key' do
      set_others_redis_key(@redis_key, rand(1...10), false)
      prev_redis_value = get_others_redis_key(@redis_key).to_i
      Asset::RedisManagedAssetsCount.compute_v2(true, @account.itil_subscription.asset_limit, '1.0')
      redis_value = get_others_redis_key(@redis_key)
      expect(redis_value).not_to be_nil
      expect(redis_value.to_i).to be_eql prev_redis_value + 1
    end

    it 'should decrement the redis key' do
      set_others_redis_key(@redis_key, rand(1...10), false) # setting a positive value
      prev_redis_value = get_others_redis_key(@redis_key).to_i
      Asset::RedisManagedAssetsCount.compute_v2(false, @account.itil_subscription.asset_limit, '-1.0')
      redis_value = get_others_redis_key(@redis_key)
      expect(redis_value).not_to be_nil
      expect(redis_value.to_i).to be_eql prev_redis_value - 1
    end

    it 'should not decrement the redis key to negative value' do
      set_others_redis_key(@redis_key, 0, false)
      Asset::RedisManagedAssetsCount.compute_v2(false, @account.itil_subscription.asset_limit, '-1.0')
      redis_value = get_others_redis_key(@redis_key)
      expect(redis_value).to be_nil
    end

    it 'should not increment exceeding the given asset limit' do
      set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
      Asset::RedisManagedAssetsCount.compute_v2(true, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, '1.0')
      expect(get_others_redis_key(@redis_key).to_i).to be_eql Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT
    end

    it 'should not retry indefinitely if the script is not loaded' do
      allow($redis_others).to receive(:evalsha).and_raise(Redis::BaseError.new('NOSCRIPT No matching script'))
      set_others_redis_key(@redis_key, rand(1...10), false)
      prev_redis_value = get_others_redis_key(@redis_key).to_i
      expect { Asset::RedisManagedAssetsCount.compute_v2(true, true, '1.0') }.to raise_error(ActiveRecord::Rollback)
      expect(get_others_redis_key(@redis_key).to_i).to be_eql prev_redis_value
    end

    it 'should not retry indefinitely and error out for unknown error' do
      allow($redis_others).to receive(:script).and_raise(Redis::BaseError.new('Unknown error'))
      set_others_redis_key(@redis_key, rand(1...10), false)
      prev_redis_value = get_others_redis_key(@redis_key).to_i
      Asset::RedisManagedAssetsCount.compute_v2(true, true, '1.0')
      expect(get_others_redis_key(@redis_key).to_i).to be_eql prev_redis_value
    end
  end
end
