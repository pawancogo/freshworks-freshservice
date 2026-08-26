# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Trial::ServiceObjects::UpdateSubscriptionTrials do

  let(:addons_entity) { Subscription::Addon.where(name: ['Business Agents']) }

  before_all do
    @account.features.send(:business_agent_addon_trial).create
  end

  context 'Business Agent addon trial is active' do

    before(:each) do
      Subscription::AddonMapping.where(account_id: @account.id).delete_all
      @ba_addon_trial = create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
      create_sub_addon_mapping('Business Agents')
      @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      @account.subscription.save(validate: false)
      @account.clear_addons_from_cache
      @account.clear_trial_addons_from_cache
      @account.subscription.reload
    end

    it 'should mark the BA addon trial as cancelled when Business Agent addon added' do
      update_obj = Trial::ServiceObjects::UpdateSubscriptionTrials.new(params: { applicable_plan_addons: addons_entity }).process
      assert_equal update_obj[:trial_addons_cancelled], addons_entity
      @ba_addon_trial.reload
      expect(@ba_addon_trial.status).to eq(Trial::Constants::TRIAL_STATUSES[:cancelled])
      expect(Account.current.trial_addons_from_cache).to eq([])
      expect(@account.features_included?(:business_agent_addon_trial)).to eq(false)
    end

    it 'should mark the BA addon trial as cancelled when Business Agent addon is not supported in plan' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
      subscription.save(validate: false)
      @account.subscription.reload
      applicable_plan_addons = Subscription::Addon.where(name: ['Api Pack V3'])
      update_obj = Trial::ServiceObjects::UpdateSubscriptionTrials.new(params: { applicable_plan_addons: applicable_plan_addons }).process
      assert_equal update_obj[:trial_addons_cancelled], addons_entity
      @ba_addon_trial.reload
      expect(@ba_addon_trial.status).to eq(Trial::Constants::TRIAL_STATUSES[:cancelled])
      expect(Account.current.trial_addons_from_cache).to eq([])
    end

    it 'should not mark BA addon trial as cancelled when other addons got added' do
      applicable_plan_addons = Subscription::Addon.where(name: ['API Pack V3'])
      update_obj = Trial::ServiceObjects::UpdateSubscriptionTrials.new(params: { applicable_plan_addons: applicable_plan_addons }).process
      assert_equal update_obj[:trial_addons_cancelled], []
      assert Account.current.trial_addons_from_cache.all? { |f| ["Business Agents"].include?(f.name) }
      @ba_addon_trial.reload
      expect(@ba_addon_trial.status).to eq(Trial::Constants::TRIAL_STATUSES[:active])
    end
  end

  context 'Business Agent addon trial is cancelled/inactive' do

    before(:each) do
      Subscription::AddonMapping.where(account_id: @account.id).delete_all
      @ba_addon_trial = create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:cancelled])
      create_sub_addon_mapping('Business Agents')
      @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      @account.subscription.save(validate: false)
      @account.clear_addons_from_cache
      @account.subscription.reload
      @account.clear_trial_addons_from_cache
    end

    it 'No addon are updated when business Agent Addon added along with other addons' do
      update_obj = Trial::ServiceObjects::UpdateSubscriptionTrials.new(params: { applicable_plan_addons: addons_entity }).process
      assert_equal update_obj[:trial_addons_cancelled], []
      expect(Account.current.trial_addons_from_cache).to eq([])
    end
  end
end
