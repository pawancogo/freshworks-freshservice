# frozen_string_literal: true
require 'spec_helper'

describe Itil::ItilSubscription do

  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper
  include Redis::OthersRedis
  include Itil::RedisKeys

  context 'total_managed_assets' do
    before :each do
      @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
      remove_others_redis_key(@redis_key)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::Probe']
      @ci = create_config_item(ci_type_id: Cmdb::CiType.hardware.id, author_type: 'Itil::Probe')
    end

    after :each do
      @ci.destroy
      remove_others_redis_key(@redis_key)
    end

    it 'should increment total_managed_assets and redis key when asset is added with discovery_enabled' do
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(@account.itil_subscription.total_managed_assets)
    end

    it 'should decrement total_managed_assets and redis key when asset is added with discovery_enabled' do
      prev_total_managed_assets = @account.itil_subscription.total_managed_assets
      @ci.update(is_discovery_enabled: false)
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(prev_total_managed_assets - 1)
    end

    it 'should not include asset with other devices type for managed assets calculation' do
      total_managed_assets = @account.itil_subscription.total_managed_assets
      create_config_item(ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:other_devices]).id, author_type: 'Itil::Probe')
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(total_managed_assets)
    end

    it 'should calculate total managed assets using sources table' do
      prev_total_managed_assets = @account.itil_subscription.total_managed_assets
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(prev_total_managed_assets)
      @ci.source_mappings.create(source_id: Cmdb::ConfigItemSource.find_by(name: 'Discovery Probe').choice_id)
      @account.system_user_from_cache.make_current
      @ci.update(is_discovery_enabled: false)
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(prev_total_managed_assets - 1)
    end

  end

  context 'total_managed_assets via source mappings' do
    before :each do
      @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
      remove_others_redis_key(@redis_key)
      @account.system_user_from_cache.make_current
      @ci = create_config_item(ci_type_id: Cmdb::CiType.hardware.id, author_type: 'Itil::Probe')
    end

    after :each do
      @ci.destroy
      remove_others_redis_key(@redis_key)
    end

    it 'should show no managed assets when there are no managed source-mappings' do
      prev_total_managed_assets = @account.itil_subscription.total_managed_assets
      @ci.update(is_discovery_enabled: false)
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(prev_total_managed_assets - 1)
    end

    it 'should increment managed asset count when managed source mapping is present' do
      prev_total_managed_assets = @account.itil_subscription.total_managed_assets
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::Probe']
      create_config_item(ci_type_id: Cmdb::CiType.hardware.id, author_type: 'Itil::Probe')
      expect(@account.config_items.where(author_type: 'Itil::Probe').count).to be_eql 2
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(prev_total_managed_assets + 1)
    end

    it 'should decrement total managed assets using sources table' do
      prev_total_managed_assets = @account.itil_subscription.total_managed_assets
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::Probe']
      second_ci = create_config_item(ci_type_id: Cmdb::CiType.hardware.id, author_type: 'Itil::Probe')
      expect(@account.config_items.where(author_type: 'Itil::Probe').count).to be_eql 2
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(prev_total_managed_assets + 1)
      second_ci.update(is_discovery_enabled: false)
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(prev_total_managed_assets)
    end

    it 'should not include asset with other devices type for managed asset calculation with sources' do
      total_managed_assets = @account.itil_subscription.total_managed_assets
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::Probe']
      create_config_item(ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:other_devices]).id, author_type: 'Itil::Probe')
      create_config_item(ci_type_id: Cmdb::CiType.hardware.id, author_type: 'Itil::Probe')
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(total_managed_assets + 1)
    end

    it 'should increment redis key from random value' do
      set_others_redis_key(@redis_key, 10)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::Probe']
      create_config_item(ci_type_id: Cmdb::CiType.hardware.id, author_type: 'Itil::Probe')
      expect(get_others_redis_key(@redis_key).to_i).to be_eql(11)
    end

  end

  describe '#asset_limit_reached?' do
    before_all do
      @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
    end

    it 'should return false when account is in itam_advanced' do
      @account.enable_itam_advanced!
      expect(@account.itil_subscription.asset_limit_reached?).to be_falsey
      @account.clear_itam_advanced!
    end

    context 'trial account' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      end

      after do
        remove_others_redis_key(@redis_key)
      end

      it 'should return false if the trial account is having managed assets within the max cap' do
        set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit, false)
        expect(@account.itil_subscription.asset_limit_reached?).to be_falsey
      end

      it 'should return true if the trial account is having managed assets equal to max cap' do
        set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
        expect(@account.itil_subscription.asset_limit_reached?).to be_truthy
      end
    end

    context 'unlimited_asset_plan account' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(true)
      end

      after do
        remove_others_redis_key(@redis_key)
      end

      it 'should return false if the unlimited asset account is having managed assets within the max cap' do
        set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit, false)
        expect(@account.itil_subscription.asset_limit_reached?).to be_falsey
      end

      it 'should return true if the unlimited asset account is having managed assets equal to max cap' do
        set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
        expect(@account.itil_subscription.asset_limit_reached?).to be_truthy
      end
    end

    context 'paid limited asset plan account' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(false)
      end

      it 'should return false if the account is having managed assets count less than subscribed limit' do
        set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit - 1, false)
        expect(@account.itil_subscription.asset_limit_reached?).to be_falsey
      end

      it 'should return true if the account is having managed assets count is equal to subscribed limit' do
        set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit, false)
        expect(@account.itil_subscription.asset_limit_reached?).to be_truthy
      end
    end

    context 'trial with unlimited asset plan' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(true)
      end

      it 'should return true if the account is having managed assets equal to max cap' do
        set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
        expect(@account.itil_subscription.asset_limit_reached?).to be_truthy
      end

      it 'should return false if the unlimited asset account is having managed assets within the max cap' do
        set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT - 5, false)
        expect(@account.itil_subscription.asset_limit_reached?).to be_falsey
      end
    end
  end

  describe '#set_asset_count' do
    before_all do
      @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
    end

    it 'should decrement the managed assets count' do
      set_others_redis_key(@redis_key, 1, false)
      expect(@account.itil_subscription.set_asset_count(false)).to be_truthy
      expect(get_others_redis_key(@redis_key).to_i).to be_eql 0
    end

    context 'trial account' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      end

      after do
        remove_others_redis_key(@redis_key)
      end

      it 'should increment the managed assets count value if assets limit is available' do
        set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT - 1, false)
        expect(@account.itil_subscription.set_asset_count(true)).to be_truthy
        expect(get_others_redis_key(@redis_key).to_i).to be_eql Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT
      end

      it 'should throw error if managed asset count exceeds max cap' do
        set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
        expect { @account.itil_subscription.set_asset_count(true) }.to raise_error(Subscription::AssetLimitError)
      end
    end

    context 'unlimited asset plan' do
      before do
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(true)
      end

      after do
        remove_others_redis_key(@redis_key)
      end

      it 'should increment the managed assets count value if limit available' do
        set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT - 1, false)
        expect(@account.itil_subscription.set_asset_count(true)).to be_truthy
        expect(get_others_redis_key(@redis_key).to_i).to be_eql Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT
      end

      it 'should throw error if managed asset count exceeds max cap' do
        set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT, false)
        expect { @account.itil_subscription.set_asset_count(true) }.to raise_error(Subscription::AssetLimitError)
      end
    end

    context 'paid limited asset plan account' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(false)
      end

      after do
        remove_others_redis_key(@redis_key)
      end

      it 'should increment the managed assets count value if limit available' do
        set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit - 1, false)
        expect(@account.itil_subscription.set_asset_count(true)).to be_truthy
        expect(get_others_redis_key(@redis_key).to_i).to be_eql @account.itil_subscription.asset_limit
      end

      it 'should throw error if the managed assets count exceeds the subscribed limit for paid account' do
        set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit, false)
        expect { @account.itil_subscription.set_asset_count(true) }.to raise_error(Subscription::AssetLimitError)
      end
    end

    context 'paid limited asset plan account with new pricing' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(false)
        @account.enable_itam_asset_pricing_v2!
      end

      after do
        remove_others_redis_key(@redis_key)
        @account.clear_itam_asset_pricing_v2!
      end

      it 'should increment the managed assets count value if limit available' do
        set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit - 1, false)
        expect(@account.itil_subscription.set_asset_count(true, 1.0)).to be_truthy
        expect(get_others_redis_key(@redis_key).to_i).to be_eql @account.itil_subscription.asset_limit.to_i
      end

      it 'should throw error if the managed assets count exceeds the subscribed limit for paid account' do
        set_others_redis_key(@redis_key, @account.itil_subscription.asset_limit, false)
        expect { @account.itil_subscription.set_asset_count(true) }.to raise_error(Subscription::AssetLimitError)
      end
    end
  end

  describe '#total_assets' do
    context 'limited assets plan' do

      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(false)
      end

      it 'should return the managed assets value in the DB for paid account' do
        expect(@account.itil_subscription.total_assets).to be_eql(@account.itil_subscription.total_managed_assets)
      end

      it 'should return 0 asset value in the DB for core paid account even itam_asset_pricing_v2 flag enabled' do
        @account.subscription.subscription_plan_id = 16
        @account.subscription.save
        @account.enable_itam_asset_pricing_v2!
        @account.itam_asset_pricing_v2?
        allow(Cmdb::CiType).to receive(:aws_s3_bucket).and_raise(ActiveRecord::RecordNotFound)
        expect(@account.itil_subscription.total_assets).to be_eql(0)
      end

      it 'should return 0 asset value in the DB for core paid account' do
        @account.subscription.subscription_plan_id = 16
        @account.subscription.save
        @account.clear_itam_asset_pricing_v2!
        @account.itam_asset_pricing_v2?
        expect(@account.itil_subscription.total_assets).to be_eql(0)
      end

      it 'should return the subscribed assets limit for paid accounts if the DB value exceeds the limit' do
        allow_any_instance_of(Itil::ItilSubscription).to receive(:total_managed_assets).and_return(@account.itil_subscription.asset_limit.to_i + 5)
        expect(@account.itil_subscription.total_assets).to be_eql(@account.itil_subscription.asset_limit)
      end

      it 'should sync the Redis key value to the DB value if the DB value exceeds the limit' do
        redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
        set_others_redis_key(redis_key, @account.itil_subscription.asset_limit.to_i - 20, false)
        allow_any_instance_of(Itil::ItilSubscription).to receive(:total_managed_assets).and_return(@account.itil_subscription.asset_limit.to_i + 5)
        expect(@account.itil_subscription.total_assets).to be_eql(@account.itil_subscription.asset_limit)
        expect(get_others_redis_key(redis_key).to_i). to be_eql(@account.itil_subscription.asset_limit.to_i + 5)
        remove_others_redis_key(redis_key)
      end
    end

    context 'trial accounts' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(false)
      end

      it 'should return the managed assets value in the DB for trial account' do
        expect(@account.itil_subscription.total_assets).to be_eql(@account.itil_subscription.total_managed_assets)
      end

      it 'should return the max managed assets limit for trial account if the DB value exceeds the limit' do
        allow_any_instance_of(Itil::ItilSubscription).to receive(:total_managed_assets).and_return(Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT + 5)
        expect(@account.itil_subscription.total_assets).to be_eql(Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT)
      end
    end

    context 'unlimited assets plan' do
      it 'should return nil value for unlimited assets plan account' do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(true)
        expect(@account.itil_subscription.total_assets).to be_nil
      end
    end

    context 'when old subscription parameter value is not nil' do

      it 'should return managed assets value when count is within the limit during subscription change from non-active to active' do
        # subscription changed from non-active to active
        non_active_old_subscription = Subscription.new(state: 'suspended')
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(non_active_old_subscription).to receive(:active?).and_return(false)
        allow_any_instance_of(Itil::ItilSubscription).to receive(:total_managed_assets).and_return(90)
        expect(@account.itil_subscription.total_assets(non_active_old_subscription)).to be_eql(@account.itil_subscription.total_managed_assets)
      end

      it 'should return managed assets value when count exceeds the limit during subscription change from non-active to active ' do
        # subscription changed from non-active to active
        non_active_old_subscription = Subscription.new(state: 'suspended')
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(non_active_old_subscription).to receive(:active?).and_return(false)
        allow_any_instance_of(Itil::ItilSubscription).to receive(:total_managed_assets).and_return(110)
        expect(@account.itil_subscription.total_assets(non_active_old_subscription)).to be_eql(@account.itil_subscription.total_managed_assets)
      end

      it 'should return max managed assets limit if the managed assets value exceeds limit when old and current subscription are trial' do
        # old and current subscription remains trial
        non_active_old_subscription = Subscription.new(state: 'trial')
        max_managed_assets_limit = Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT
        redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
        set_others_redis_key(redis_key, max_managed_assets_limit + 5)
        err_msg = "DB count breached asset limit for account: #{ @account.id }, limit: #{ max_managed_assets_limit }, DB count: #{ max_managed_assets_limit + 5 }, Redis value: #{ get_others_redis_key(redis_key) }"
        allow_any_instance_of(Subscription).to receive(:active?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        allow_any_instance_of(Itil::ItilSubscription).to receive(:total_managed_assets).and_return(max_managed_assets_limit + 5)
        expect(Rails.logger).to receive(:error).with(err_msg)
        expect(@account.itil_subscription.total_assets(non_active_old_subscription)).to be_eql(max_managed_assets_limit)
      end

      it 'should return the subscribed asset limit when managed assets value exceeds limit for paid account when old and current subscription are active' do
        # old and current subscription remains active
        active_old_subscription = Subscription.new(state: 'active')
        redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
        set_others_redis_key(redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT + 5)
        err_msg = "DB count breached asset limit for account: #{ @account.id }, limit: #{ 1100 }, DB count: #{ 1110 }, Redis value: #{ get_others_redis_key(redis_key) }"
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Itil::ItilSubscription).to receive(:total_managed_assets).and_return(1110)
        allow_any_instance_of(Itil::ItilSubscription).to receive(:asset_limit).and_return(1100)
        expect(Rails.logger).to receive(:error).with(err_msg)
        expect(@account.itil_subscription.total_assets(active_old_subscription)).to be_eql(1100)
      end

      it 'should return managed assets value when managed assets value is within the limit for paid account when old and current subscription are active' do
        # old and current subscription remains active
        active_old_subscription = Subscription.new(state: 'active')
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Itil::ItilSubscription).to receive(:total_managed_assets).and_return(90)
        expect(@account.itil_subscription.total_assets(active_old_subscription)).to be_eql(@account.itil_subscription.total_managed_assets)
      end
    end
  end

  describe '#managed_assets_count_from_redis' do
    before_all do
      @redis_key = Itil::RedisKeys::TOTAL_ASSETS % { account_id: @account.id }
    end

    after do
      remove_others_redis_key(@redis_key)
    end

    it 'should set the redis key and return the managed assets count if redis key not exist' do
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      remove_others_redis_key(@redis_key)
      expect(@account.itil_subscription.send(:managed_assets_count_from_redis).to_i).to be_eql(@account.itil_subscription.total_managed_assets)
    end

    it 'should return the managed assets count in redis for trial accounts' do
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      set_others_redis_key(@redis_key, @account.itil_subscription.total_managed_assets, false)
      expect(@account.itil_subscription.send(:managed_assets_count_from_redis).to_i).to be_eql(@account.itil_subscription.total_managed_assets)
    end

    it 'should return the managed assets count in redis for unlimited asset plan accounts' do
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      allow_any_instance_of(Subscription).to receive(:unlimited_asset_plan?).and_return(true)
      set_others_redis_key(@redis_key, Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT - 1, false)
      expect(@account.itil_subscription.send(:managed_assets_count_from_redis).to_i).to be_eql(Itil::ItilSubscription::MAX_MANAGED_ASSETS_LIMIT - 1)
    end

    it 'should return the managed assets count in redis for asset subscribed account' do
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      set_others_redis_key(@redis_key, @account.itil_subscription.total_managed_assets, false)
      expect(@account.itil_subscription.send(:managed_assets_count_from_redis).to_i).to be_eql(@account.itil_subscription.total_managed_assets)
    end
  end

  context 'Interstellar/FM redis key - Removal' do
    before(:each) do
      BaseRedis.set_key(Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id }, 2)
    end

    it 'should remove the key when state changes from trial to any state' do
      subscription = @account.subscription
      original_state = subscription.state
      subscription.update(state: Subscription::TRIAL) # current state
      expect(BaseRedis.get_key(Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id })).to eq('2') # 2 denotes ticket
      subscription.reload
      subscription.update(state: Subscription::SUSPENDED)
      expect(BaseRedis.get_key(Redis::RedisKeys::COMPLETED_FM_EVENTS % { account_id: @account.id })).to be_nil
    ensure
      subscription.update(state: original_state)
    end
  end

  describe '#folder_hierarchy_move_folders_to_root' do
    context 'when the plan is changed ' do
      context 'when the plan is not a enterprise or pro plan' do
        it 'enqueues the MoveDescendantArticlesToRootWorker' do
          allow(@account.subscription).to receive(:plan_changed?).and_return(true)
          allow(SidekiqWorker).to receive(:enqueue).with(Solution::Folder::MoveDescendantArticlesToRootWorker, {})
          @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
          @account.subscription.send(:folder_hierarchy_move_folders_to_root)
        end
      end
      context 'when the plan is a enterprise or pro plan' do
        it 'does not enqueue to MoveDescendantArticlesToRootWorker' do
          allow(@account.subscription).to receive(:plan_changed?).and_return(true)
          expect(SidekiqWorker).not_to receive(:enqueue).with(Solution::Folder::MoveDescendantArticlesToRootWorker, {})
          @account.subscription.update(plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise])
          @account.subscription.send(:folder_hierarchy_move_folders_to_root)
        end
      end
    end
    context 'when the plan is not changed' do
      it 'does not enqueue to MoveDescendantArticlesToRootWorker' do
          allow(@account.subscription).to receive(:plan_changed?).and_return(false)
          expect(SidekiqWorker).not_to receive(:enqueue).with(Solution::Folder::MoveDescendantArticlesToRootWorker, {})
          @account.subscription.send(:folder_hierarchy_move_folders_to_root)
        end
    end
  end

  context 'Interstellar customer info/ segment redis key - Removal' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:grow_calendly_req_demo?).and_return(true)
      BaseRedis.set_key(Redis::RedisKeys::ACCOUNT_SEGMENT_INFO % { account_id: @account.id }, Account::ACCOUNT_SEGMENT_TYPES[:smb])
      account_info = {}
      account_info['account_executive_mail'] = 'manager@freshservice.com'
      account_info['segment'] = 'SMB'
      $redis_others.mapped_hmset(Redis::RedisKeys::INTERSTELLAR_ACCOUNT_INFO % {account_id: @account.id}, account_info)
    end

    it 'should remove the key when state changes from trial to any state' do
      subscription = @account.subscription
      original_state = subscription.state
      subscription.update(state: Subscription::TRIAL) # current state
      subscription.reload
      subscription.update(state: Subscription::SUSPENDED)
      expect(BaseRedis.get_key(Redis::RedisKeys::ACCOUNT_SEGMENT_INFO % { account_id: @account.id })).to be_nil
      expect(BaseRedis.get_key(Redis::RedisKeys::INTERSTELLAR_ACCOUNT_INFO % { account_id: @account.id })).to be_nil
    ensure
      subscription.update(state: original_state)
    end
  end

  describe 'Callbacks' do
    context 'after_commit on update' do
      it 'calls sync_account_in_feature_management_portal if plan_changed?' do
        Sidekiq::Testing.fake! do
          expect do
            subscription = @account.subscription
            allow(subscription).to receive(:sync_account_in_feature_management_portal).and_call_original
            subscription.update(plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro])
            expect(subscription).to have_received(:sync_account_in_feature_management_portal)
          end.to change(FeatureManagement::AccountSyncWorker.jobs, :size).by(1)
        end
      end

      it 'calls sync_account_in_feature_management_portal if state_changed?' do
        Sidekiq::Testing.fake! do
          expect do
            subscription = @account.subscription
            allow(subscription).to receive(:process_features_on_subscription_activation).and_return(true)
            allow(subscription).to receive(:sync_account_in_feature_management_portal).and_call_original
            subscription.update(state: Subscription::ACTIVE)
            expect(subscription).to have_received(:sync_account_in_feature_management_portal)
          end.to change(FeatureManagement::AccountSyncWorker.jobs, :size).by(1)
        end
      end

      it 'does not call sync_account_in_feature_management_portal if neither plan_changed? nor state_changed?' do
        Sidekiq::Testing.fake! do
          expect do
            subscription = @account.subscription
            allow(subscription).to receive(:plan_changed?).and_return(false)
            allow(subscription).to receive(:state_changed?).and_return(false)

            expect(subscription).not_to receive(:sync_account_in_feature_management_portal)
            subscription.run_callbacks(:commit)
          end.not_to change(FeatureManagement::AccountSyncWorker.jobs, :size)
        end
      end
    end
  end

  describe 'change_requester_limit_key' do
    it 'should change requester limit key' do
      allow(@account.itil_subscription).to receive(:saved_change_to_requester_limit).and_return true
      expect(described_class.new.send(:change_requester_limit_key)).to eq(nil)
    end
  end

  describe 'Instance Management cases' do
    it 'does not enqueue worker to update when subscription is suspended or downgraded and IM feature is absent' do
      $redis_others.set(InstanceManagement::ClonedInstance.im_limit_key, 3)
      subscription = @account.subscription
      allow_any_instance_of(Subscription).to receive(:subscription_suspended?).and_return(true)
      subscription.billing_id = rand(1..10)
      subscription.save!
      expect($redis_others.get(InstanceManagement::ClonedInstance.im_limit_key)).to eq('3')
    end

    it 'does not enqueue worker to update when subscription is suspended/downgraded and cloned instances are not present' do
      $redis_others.set(InstanceManagement::ClonedInstance.im_limit_key, 3)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive_message_chain(:current, :cloned_instances, :other_active_instances, :blank?).and_return(true)
      subscription = @account.subscription
      allow(subscription).to receive(:subscription_suspended?).and_return(true)
      subscription.billing_id = rand(1..10)
      subscription.save!
      expect($redis_others.get(InstanceManagement::ClonedInstance.im_limit_key)).to eq('3')
    end

    it 'should enqueue worker to update when subscription is suspended/downgraded' do
      $redis_others.set(InstanceManagement::ClonedInstance.im_limit_key, 3)
      allow_any_instance_of(Account).to receive(:instance_management_enabled?).and_return(true)
      InstanceManagement::ClonedInstance.find_by(cloned_account_id: Account.current.id) || InstanceManagement::ClonedInstance.create_default_instance
      FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4))
      subscription = @account.subscription
      allow(subscription).to receive(:subscription_suspended?).and_return(true)
      subscription.billing_id = rand(1..10)
      subscription.save!
    end
  end

  describe 'TFS unification (plan_upgraded_to_tfs / sync_tfs_fields)' do
    let(:subscription) { @account.subscription }

    describe '#plan_upgraded_to_tfs?' do
      it 'is falsey when tfs_unification? is false' do
        allow(@account).to receive(:tfs_unification?).and_return(false)
        allow(subscription).to receive(:plan_changed?).and_return(true)

        expect(subscription.send(:plan_upgraded_to_tfs?)).to be_falsey
      end

      it 'returns false when plan did not change' do
        allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(true)
        allow(subscription).to receive(:plan_changed?).and_return(false)

        expect(subscription.send(:plan_upgraded_to_tfs?)).to eq(false)
      end

      it 'returns true only for Pro → Enterprise/Forest upgrade' do
        allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(true)
        allow(subscription).to receive(:plan_changed?).and_return(true)
        enterprise_id = SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID.key('Enterprise')
        pro_id = SubscriptionPlan::ML_TFS_PRO_PLAN.keys.first
        allow(subscription).to receive(:subscription_plan_id).and_return(enterprise_id)
        allow(subscription).to receive(:saved_change_to_subscription_plan_id).and_return([pro_id, enterprise_id])

        expect(subscription.send(:plan_upgraded_to_tfs?)).to eq(true)
      end

      it 'returns false for non-TFS → Pro (new TFS entry)' do
        allow(@account).to receive(:tfs_unification?).and_return(true)
        allow(subscription).to receive(:plan_changed?).and_return(true)
        pro_id = SubscriptionPlan::ML_TFS_PRO_PLAN.keys.first
        allow(subscription).to receive(:subscription_plan_id).and_return(pro_id)
        allow(subscription).to receive(:saved_change_to_subscription_plan_id).and_return([4, pro_id])

        expect(subscription.send(:plan_upgraded_to_tfs?)).to eq(false)
      end

      it 'returns false when downgrading from Enterprise to Pro' do
        allow(@account).to receive(:tfs_unification?).and_return(true)
        allow(subscription).to receive(:plan_changed?).and_return(true)
        enterprise_id = SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID.key('Enterprise')
        pro_id = SubscriptionPlan::ML_TFS_PRO_PLAN.keys.first
        allow(subscription).to receive(:subscription_plan_id).and_return(pro_id)
        allow(subscription).to receive(:saved_change_to_subscription_plan_id).and_return([enterprise_id, pro_id])

        expect(subscription.send(:plan_upgraded_to_tfs?)).to eq(false)
      end
    end

    describe '#remove_tfs_config_fields (tfs_unification? = true branch)', :sidekiq_testing_inline do
      let(:subscription) { @account.subscription }

      it 'returns early when plan is not in ML_TFS_PRO_PLAN and tfs_unification? is true' do
        allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(true)
        non_pro_id = SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID.key('Enterprise')
        allow(subscription).to receive(:subscription_plan_id).and_return(non_pro_id)

        expect { subscription.send(:remove_tfs_config_fields) }.not_to raise_error
      end

      it 'removes restricted fields and saves config when plan is ML_TFS_PRO_PLAN and tfs_unification? is true' do
        allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(true)
        pro_id = SubscriptionPlan::ML_TFS_PRO_PLAN.keys.first
        current_plan_id = subscription.plan_id
        begin
          subscription.plan_id = pro_id
          subscription.save(validate: false)

          config_data = {
            fields: %w[priority category],
            eligible_fields: %w[impact category]
          }
          ml_tfs = double(config: config_data, save: true)
          allow(::Config).to receive(:ml_tfs).and_return(ml_tfs)

          helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
          allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
          allow(helper).to receive(:push_tfs_field_destroy_events)

          subscription.send(:remove_tfs_config_fields)

          expect(ml_tfs).to have_received(:save)
          expect(helper).to have_received(:push_tfs_field_destroy_events).with(
            removed_fields: Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN
          )
        ensure
          subscription.plan_id = current_plan_id
          subscription.save(validate: false)
        end
      end
    end

    describe '#sync_tfs_fields', :sidekiq_testing_inline do
      it 'delegates to TicketFieldSuggesterHelper' do
        helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
        allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
        allow(helper).to receive(:sync_tfs_fields)

        subscription.send(:sync_tfs_fields)

        expect(helper).to have_received(:sync_tfs_fields)
      end
    end
  end
end
