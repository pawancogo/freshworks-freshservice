# frozen_string_literal: true
require_relative '../spec_helper'

# Subscription related cases in Account here
describe Account do

  context 'downgrade count mismatch' do
    def config_hash(params = {})
      {
        agent_limit: params.dig(:agent_limit) || 100,
        asset_size: params.dig(:asset_size) || 1000,
        requester_pm_total_licenses: params.dig(:requester_pm_total_licenses) || 100,
        subscription_plan_id: 14,
        business_agents: params.dig(:business_agents)
      }
    end

    def hash_dump(agent_limit, business_agents, cb_ba_addon_plan)
      {
        cloud_type_change: true,
        esm_to_itsm: true,
        itsm_to_esm: false,
        cb_itsm_cloud_type: true,
        cb_esm_cloud_type: false,
        cb_cloud_type: 'ITSM',
        agent_limit: agent_limit,
        business_agents: business_agents,
        cb_ba_addon_plan: cb_ba_addon_plan,
        unused_licenses: 0
      }
    end

    it 'should return true if subscribed agent limit is lesser than db agents' do
      allow_any_instance_of(Account).to receive(:subscription_changes_request).and_return(config_hash({ agent_limit: 5 }))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return([1, 2, 3, 4, 5, 6])
      expect(@account.downgrade_count_mismatch).to eq([:agent])
    end

    it 'should return true if subscribed asset limit is lesser than db assets' do
      allow_any_instance_of(Account).to receive(:subscription_changes_request).and_return(config_hash({ asset_limit: 500 }))
      allow_any_instance_of(Account).to receive(:total_assets).and_return(nil)
      allow_any_instance_of(Account).to receive(:agent_downgrade_count_mismatch).and_return(false)
      expect(@account.downgrade_count_mismatch).to eq([:asset])
    end

    it 'should return if subscribed project licenses limit is lesser than db project only users' do
      allow_any_instance_of(Account).to receive(:subscription_changes_request).and_return(config_hash({ requester_pm_total_licenses: 100 }))
      allow_any_instance_of(Account).to receive(:agent_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:asset_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Subscription).to receive(:issued_requester_pm_licenses).and_return(200)
      expect(@account.downgrade_count_mismatch).to eq([:project])
    end

    it 'should return true if subscribed business agent licenses is lesser than db business agents' do
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:subscription_changes_request).and_return(config_hash({ business_agents: 10 }))
      allow_any_instance_of(Account).to receive(:agent_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:asset_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Subscription).to receive(:project_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(20)
      expect(@account.downgrade_count_mismatch).to eq([:business_agents])
    end

    it 'should return false if all mismatches are false' do
      allow_any_instance_of(Account).to receive(:subscription_changes_request).and_return(config_hash)
      allow_any_instance_of(Account).to receive(:agent_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:asset_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:project_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:business_agents_downgrade_count_mismatch).and_return(false)
      expect(@account.downgrade_count_mismatch).to eq([])
    end

    it 'should return true if subscribed agent limit is lesser than db agents in esm to itsm' do
      @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
      allow_any_instance_of(Account).to receive(:subscription_changes_request).and_return(config_hash({ agent_limit: 5 }))
      allow_any_instance_of(Billing::Helper::CloudTypeChangeHelper).to receive(:hash_dump).and_return(hash_dump(6, 0, false))
      plan_change_dump = @account.plan_change_dump
      expect(@account.downgrade_count_mismatch(plan_change_dump)).to eq([:agent])
    end

    it 'should return true if subscribed business agent licenses is lesser than db business agents in esm to itsm' do
      @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:subscription_changes_request).and_return(config_hash({ business_agents: 10 }))
      allow_any_instance_of(Account).to receive(:agent_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:asset_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Subscription).to receive(:project_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Billing::Helper::CloudTypeChangeHelper).to receive(:hash_dump).and_return(hash_dump(10, 20, true))
      plan_change_dump = @account.plan_change_dump
      expect(@account.downgrade_count_mismatch(plan_change_dump)).to eq([:business_agents])
    end

    it 'should return false if all mismatches are false' do
      @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
      allow_any_instance_of(Account).to receive(:subscription_changes_request).and_return(config_hash)
      allow_any_instance_of(Account).to receive(:agent_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:asset_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:project_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Account).to receive(:business_agents_downgrade_count_mismatch).and_return(false)
      allow_any_instance_of(Billing::Helper::CloudTypeChangeHelper).to receive(:hash_dump).and_return(hash_dump(100, 0, false))
      plan_change_dump = @account.plan_change_dump
      expect(@account.downgrade_count_mismatch(plan_change_dump)).to eq([])
    end
  end

  it 'returns display_name of the subscription plan' do
    expect(@account.plan_name).not_to be(nil)
  end

  it 'returns plan display_name of the subscription plan ' do
    expect(@account.display_name).not_to be(nil)
  end

  it '#plan_has_feature? should return false in case of invalid feature' do
    expect(@account.plan_has_feature?(:enterprise, :invalid_feature)).to eq(false)
  end

  context 'addon_from_cache' do
    it 'should return addons from cache' do
      Subscription::AddonMapping.where(account_id: @account.id).delete_all
      @account.subscription.reload
      @account.clear_addons_from_cache
      plan_entity = SubscriptionPlan.find_by(name:  'Enterprise')
      addons_entity = Subscription::Addon.where(name: 'Business Agents')
      applicable_plan_addons = @account.subscription.applicable_addons(addons_entity, plan_entity)
      cb_addon_params = {"business_agents": { "id": 'business_agents', "quantity": 10, "unit_price": 3900 }}
      Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: cb_addon_params, applicable_plan_addons: applicable_plan_addons}).process
      @account.addons_from_cache.key?(:business_agents).should eql true
      @account.addons_from_cache.dig(:business_agents, :quantity).should eql 10
    ensure
      Subscription::AddonMapping.where(account_id: @account.id).delete_all
      @account.subscription.reload
      @account.clear_addons_from_cache
    end

    it 'should clear addons from cache' do
      @account.clear_addons_from_cache
      @account.addons_from_cache.present?.should eql false
    end

    it 'redirects to subscription details page' do
      organisation = Organisation.create(name: Faker::Lorem.word, msp_org: true, org_uid: Faker::Number.number(digits: 18), domain: Faker::Internet.domain_name)
      ubx_subscription_id = Faker::Number.number(digits: 18)
      allow_any_instance_of(Account).to receive(:organisation).and_return(organisation)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      expect(@account.subscription_url).to eq "https://#{organisation.domain}/subscriptions/#{ubx_subscription_id}/details"
    ensure
      Organisation.find_by(id: organisation.id).destroy
    end

  end
end
