# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Trial::Service::SubscriptionsService do

  context 'Trial Addons Added' do
    it 'should create business agent addon for Enterprise Plan along with other addons' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.addons = [Subscription::Addon.find_by(name: "Api Pack V3")]
      subscription.save(validate: false)
      @account.clear_subscription_from_cache
      @account.subscription.reload
      trial_addons = {addons: [{ id: 'business_agents', quantity: '10', subscription_addon_id: Subscription::Addon.find_by(name: "Business Agents").id }]}.with_indifferent_access
      addon_trial_obj = Trial::Service::SubscriptionsService.call(params: trial_addons, action: :create)
      expect(addon_trial_obj[:status]).to eq(:ok)
      assert Account.current.addons.all? { |f| ["Api Pack V3", "Business Agents"].include?(f.name) }
      assert Account.current.trial_addons_from_cache.all? { |f| ["Business Agents"].include?(f.name) }
      expect(Account.current.subscription_trials.first.entity_id).to eq(Subscription::Addon.find_by(name: "Business Agents").id)
    end

    it 'should not create business agent addon' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      @account.clear_trial_addons_from_cache
      @account.subscription.reload
      SubscriptionTrial.delete_all
      trial_addons = { addons: [{ id: 'businessagents', quantity: '10', subscription_addon_id: ''}]}.with_indifferent_access
      allow_any_instance_of(Billing::InitiateFeatureSync).to receive(:perform).and_raise(RuntimeError.new)
      addon_trial_obj = Trial::Service::SubscriptionsService.call(params: trial_addons, action: :create)
      expect(addon_trial_obj[:status]).to eq(:error)
      expect(Account.current.addons).to eq([])
      expect(Account.current.trial_addons_from_cache).to eq([])
      expect(Account.current.subscription_trials).to eq([])
    end
  end

  context 'Trial Addons cancelled' do
    let(:subscription_billing_id) { Subscription::Addon.find_by(name: 'Business Agents').id }
    let(:trial_addons) { {addons: [{id: 'business_agents', 'subscription_addon_id' => subscription_billing_id}]} }

    before(:each) do
      @account.subscription_trials.delete_all
      create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
      create_sub_addon_mapping('Business Agents')
      @account.reload
    end

    it 'should cancel business agent addon' do
      addon_trial_obj = described_class.new(action: :cancel, params: trial_addons).call
      expect(addon_trial_obj[:status]).to eq(:ok)
      expect(@account.reload.subscription_trials.first.status).to eq(Trial::Constants::TRIAL_STATUSES[:cancelled])
      expect(@account.features_included?(:business_agent_addon_trial)).to eq(false)
    end

    it 'should log the error, sets the status to :error, and returns the response if an error occurs' do
      allow_any_instance_of(Billing::InitiateFeatureSync).to receive(:perform).and_raise(RuntimeError.new)
      expect(Rails.logger).to receive(:tagged).with("Addons-Service #{@account.id}")
      addon_trial_obj = described_class.new(action: :cancel, params: trial_addons).call
      expect(addon_trial_obj[:status]).to eq(:error)
    end
  end

  context 'Trial Addons extended' do
    before(:each) do
      create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
      create_sub_addon_mapping('Business Agents')
    end

    let(:days_count) { 7 }
    let(:subscription_addon_id) { Subscription::Addon.find_by(name: 'Business Agents').id }

    it 'should extend trial by 7 days' do
      prev_trial_ends_at = @account.subscription_trials.last.days_left_till_trial_end
      response = Trial::Service::SubscriptionsService.call(action: :extend, params: {addons: [{id: 'business_agents', 'subscription_addon_id' => subscription_addon_id}], extend_days: days_count})
      subscription_trial = @account.subscription_trials.last
      expect(subscription_trial.days_left_till_trial_end).to eq(prev_trial_ends_at + days_count)
      expect(subscription_trial.status).to eq(Trial::Constants::TRIAL_STATUSES[:active])
      expect(response).to eq(:ok)
    end

    it 'should not extend trial' do
      prev_trial_ends_at = @account.subscription_trials.last.days_left_till_trial_end
      allow_any_instance_of(Trial::ServiceObjects::Subscription).to receive(:extend).and_raise('Exception')
      expect(Rails.logger).to receive(:tagged).with("Addons-Service #{@account.id}")
      expect(NewRelic::Agent).to receive(:notice_error).with(Exception, {description: 'error occured while extending trial'})
      response = Trial::Service::SubscriptionsService.call(action: :extend, params: {addons: [{id: 'business_agents', 'subscription_addon_id' => subscription_addon_id}], extend_days: days_count})
      expect(@account.subscription_trials.last.days_left_till_trial_end).to_not eq(prev_trial_ends_at + days_count)
      expect(response).to eq(:error)
    end
  end
end
