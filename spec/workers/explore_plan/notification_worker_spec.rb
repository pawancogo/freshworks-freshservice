# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ExplorePlan::NotificationWorker do

  before(:each) do
    @actor = add_new_user(@account).make_current
    @trial_subscription = ExplorePlan::TrialSubscription.create(actor: @actor, from_plan: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.invert['Starter'], trial_plan: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.invert['Enterprise'], ends_at: Time.now.utc, status: 1)
    @actor.destroy
  end

  describe '#perform' do
    it 'calls ExplorePlan::RollbackUpgradedTrialSubscription.initiate_rollback' do
      args = {is_agent: true, is_support: true, action: 'trial_activated'}
      expect(ExplorePlan::NotificationWorker.new.perform(args)).to be_a Mail::Message
    end

    it 'calls ExplorePlan::NotificationWorker - trial_cancelled' do
      args = {is_support: false, action: 'trial_cancelled'}
      expect(ExplorePlan::NotificationWorker.new.perform(args)).to be_nil
    end

    it 'calls ExplorePlan::NotificationWorker - trial_expiring' do
      args = {is_support: true, action: 'trial_expiring'}
      expect(ExplorePlan::NotificationWorker.new.perform(args)).to be_a Mail::Message
    end

    it 'calls ExplorePlan::NotificationWorker - trial_expired' do
      args = {is_support: true, action: 'trial_expired'}
      expect(ExplorePlan::NotificationWorker.new.perform(args)).to be_a Mail::Message
    end
  end
end
