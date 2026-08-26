# frozen_string_literal: true
RSpec.describe Cache::Memcache::Global do
  let(:subscription_plans) { SubscriptionPlan.all.to_a }
  describe '.subscription_plans_from_cache' do

    context 'when subscription plans are cached' do
      before do
        allow(MemcacheKeys).to receive(:fetch).with(MemcacheKeys::ALL_SUBSCRIPTION_PLANS).and_return(subscription_plans)
      end

      it 'returns the cached subscription plans' do
        expect(described_class.subscription_plans_from_cache).to eq(subscription_plans)
      end
    end

    context 'when subscription plans are not cached' do
      before do
        described_class.clear_subscription_plans_from_cache
        allow(MemcacheKeys).to receive(:fetch).with(MemcacheKeys::ALL_SUBSCRIPTION_PLANS).and_return(nil)
      end

      it 'fetches and caches the subscription plans' do
        expect(SubscriptionPlan).to receive(:all).and_return(subscription_plans)
        expect(MemcacheKeys).to receive(:fetch).with(MemcacheKeys::ALL_SUBSCRIPTION_PLANS).and_call_original
        expect(described_class.subscription_plans_from_cache).to eq(subscription_plans)
      end
    end
  end

  describe '.clear_subscription_plans_from_cache' do
    it 'deletes the subscription plans key from cache' do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(MemcacheKeys::ALL_SUBSCRIPTION_PLANS)
      described_class.clear_subscription_plans_from_cache
    end

    it 'should reset the instance variable' do
      allow(MemcacheKeys).to receive(:fetch).with(MemcacheKeys::ALL_SUBSCRIPTION_PLANS).and_return(subscription_plans)
      expect(MemcacheKeys).to receive(:delete_from_cache).with(MemcacheKeys::ALL_SUBSCRIPTION_PLANS)
      expect(described_class.subscription_plans_from_cache).to eq(subscription_plans)
      expect(described_class.instance_variable_get(:@subscription_plans_from_cache)).to eq(subscription_plans)
      described_class.clear_subscription_plans_from_cache
      expect(described_class.instance_variable_get(:@subscription_plans_from_cache)).to eq(nil)
    end

    it 'should clear_subscription_plans_from_cache after any update in SubscriptionPlan' do
      expect(described_class).to receive(:clear_subscription_plans_from_cache)
      plan = subscription_plans.sample
      plan.name = Faker::Lorem.word
      plan.save!
    end
  end

  describe '.fetch_mkp_devops_apps_from_cache' do

    context 'when devops_category_app are cached' do
      before do
        allow(MemcacheKeys).to receive(:fetch).with(MemcacheKeys::MARKETPLACE_DEVOPS_CATEGORY, MarketplaceConfig::CACHE_INVALIDATION_TIME).and_return(devops_response)
      end

      it 'returns the cached subscription plans' do
        expect(described_class.fetch_mkp_devops_apps_from_cache).to eq(devops_response)
      end
    end
  end

  describe 'clear_mkp_devops_apps_cache' do
    it 'deletes the subscription plans key from cache' do
      expect(MemcacheKeys).to receive(:delete_from_cache).with(MemcacheKeys::ALL_SUBSCRIPTION_PLANS)
      described_class.clear_subscription_plans_from_cache
    end

    it 'returns nil if not cached' do
      described_class.clear_mkp_devops_apps_cache
      allow(MemcacheKeys).to receive(:fetch).with(MemcacheKeys::MARKETPLACE_DEVOPS_CATEGORY).and_return(nil)
    end
  end

  describe 'fetch_cas' do
    let(:cas_token) { 'cas-token' }
    let(:cas_token_zero) { 0 }
    let(:key) { 'test-key' }
    let(:expiry) { 1.day.to_i }
    let(:cache_data) { 'cache-data' }
    let(:db_data) { 'db-data' }
    it 'concat key when its an array' do
      keys = %w[1 2 3]
      expect(ActiveSupport::Cache).to receive(:expand_cache_key).with(keys)
      MemcacheKeys.fetch_cas(keys)
    end

    it 'calls the block and sets cache with CAS' do
      allow(MemcacheKeys).to receive(:get_with_cas).with(key).and_return([nil, cas_token])
      expect(MemcacheKeys).to receive(:set_with_cas).with(key, db_data, cas_token, expiry)
      result = MemcacheKeys.fetch_cas(key, expiry) { db_data }
      expect(result).to eq(db_data)
    end

    it 'calls without block and sets cache with CAS' do
      allow(MemcacheKeys).to receive(:get_with_cas).with(key).and_return([nil, cas_token])
      expect(MemcacheKeys).not_to receive(:set_with_cas)
      MemcacheKeys.fetch_cas(key, expiry)
    end

    it 'calls the block and sets cache with CAS zero' do
      allow(MemcacheKeys).to receive(:get_with_cas).with(key).and_return([nil, cas_token_zero])
      expect(MemcacheKeys).to receive(:add).with(key, db_data, expiry)
      result = MemcacheKeys.fetch_cas(key, expiry) { db_data }
      expect(result).to eq(db_data)
    end

    it 'should fail to save when add failed' do
      allow(MemcacheKeys).to receive(:get_with_cas).with(key).and_return([nil, cas_token_zero])
      expect(MemcacheKeys).to receive(:add).with(key, db_data, expiry).and_return(false)
      MemcacheKeys.fetch_cas(key, expiry) { db_data }
    end

    it 'should add cache data when token was zero' do
      allow(MemcacheKeys).to receive(:get_with_cas).with(key).and_return([nil, cas_token_zero])
      result = MemcacheKeys.fetch_cas(key, expiry) { db_data }
      expect(result).to eq(db_data)
    end

    it 'return cache data when available' do
      allow(MemcacheKeys).to receive(:get_with_cas).with(key).and_return([cache_data, cas_token])
      result = MemcacheKeys.fetch_cas(key, expiry)
      expect(result).to eq(cache_data)
    end
  end

  describe 'cache expiry override' do
    context 'when expiry is greater than STAGING_EXPIRY' do
      context '#cache' do
        it 'should overide the expiry when the environment is staging and not load test' do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(false)
           expect($memcache).to receive(:set).with("a", "b", MemcacheKeys::STAGING_EXPIRY, false)
          MemcacheKeys.cache("a", "b", 10.days.to_i)
        end

        it 'should not overide the expiry when the environment is staging and load test' do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(true)
          expect($memcache).to receive(:set).with("a", "b", 10.days.to_i, false)
          MemcacheKeys.cache("a", "b", 10.days.to_i)
        end

        it 'should not overide the expiry when the environment is not staging' do
          allow(EnvHelper).to receive(:staging?).and_return(false)
          expect($memcache).to receive(:set).with("a", "b", 10.days.to_i, false)
          MemcacheKeys.cache("a", "b", 10.days.to_i)
        end
      end
      context '#set_with_cas' do
        it 'should overide the expiry when the environment is staging and not load test' do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(false)
          expect($memcache).to receive(:set_cas).with("a", "b", "token", MemcacheKeys::STAGING_EXPIRY)
          MemcacheKeys.set_with_cas("a", "b", "token", 10.days.to_i)
        end

        it 'should not overide the expiry when the environment is staging and load test' do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(true)
          expect($memcache).to receive(:set_cas).with("a", "b", "token", 10.days.to_i)
          MemcacheKeys.set_with_cas("a", "b", "token", 10.days.to_i)
        end

        it 'should not overide the expiry when the environment is not staging' do
          allow(EnvHelper).to receive(:staging?).and_return(false)
          expect($memcache).to receive(:set_cas).with("a", "b", "token", 10.days.to_i)
          MemcacheKeys.set_with_cas("a", "b", "token", 10.days.to_i)
        end
      end
    end

    context 'when expiry is lesser than STAGING_EXPIRY' do
      context '#cache' do
        it 'should not overide the expiry when the environment is staging and not load test' do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(false)
          expect($memcache).to receive(:set).with("a", "b", 1.day.to_i, false)
          MemcacheKeys.cache("a", "b", 1.day.to_i)
        end

        it 'should not overide the expiry when the environment is staging and load test' do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(true)
          expect($memcache).to receive(:set).with("a", "b", 1.day.to_i, false)
          MemcacheKeys.cache("a", "b", 1.day.to_i)
        end

        it 'should not overide the expiry when the environment is not staging' do
          allow(EnvHelper).to receive(:staging?).and_return(false)
          expect($memcache).to receive(:set).with("a", "b", 1.day.to_i, false)
          MemcacheKeys.cache("a", "b", 1.day.to_i)
        end
      end
      context '#set_with_cas' do
        it 'should not overide the expiry when the environment is staging and not load test' do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(false)
          expect($memcache).to receive(:set_cas).with("a", "b", "token", 1.day.to_i)
          MemcacheKeys.set_with_cas("a", "b", "token", 1.day.to_i)
        end

        it 'should not overide the expiry when the environment is staging and load test' do
          allow(EnvHelper).to receive(:staging?).and_return(true)
          allow(EnvHelper).to receive(:load_test?).and_return(true)
          expect($memcache).to receive(:set_cas).with("a", "b", "token", 1.day.to_i)
          MemcacheKeys.set_with_cas("a", "b", "token", 1.day.to_i)
        end

        it 'should not overide the expiry when the environment is not staging' do
          allow(EnvHelper).to receive(:staging?).and_return(false)
          expect($memcache).to receive(:set_cas).with("a", "b", "token", 1.day.to_i)
          MemcacheKeys.set_with_cas("a", "b", "token", 1.day.to_i)
        end
      end
    end
  end

  private

  def devops_response
    azure_devops = Itil::CredentialsConstants::DEVOPS_APP_NAME[1]
    github_devops = Itil::CredentialsConstants::DEVOPS_APP_NAME[0]
    { azure_devops => ({ id: '8941', name: '', type: 'marketplace', subscription_type: 'free', state: (['live']), categories: ([{ id: '11', name: 'azure_devops', type: 'product', product: 'freshservice', global_category: ({ id: '151', name: 'DevOps' }) }]), 'locale' => ({ 'texts' => ({ 'display_name' => 'Azure DevOps Connector' }) }) }), github_devops => ({ id: '8941', name: '', type: 'marketplace', subscription_type: 'free', state: (['live']), categories: ([{ id: '11', name: 'github_devops', type: 'product', product: 'freshservice', global_category: ({ id: '151', name: 'DevOps' }) }]), 'locale' => ({ 'texts' => ({ 'display_name' => 'Github Connector' }) }) })}
  end
end
