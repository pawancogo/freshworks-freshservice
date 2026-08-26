# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ExplorePlan::RollbackUpgradedTrialSubscriptionWorker do

  before(:each) do
    @trial_subscription = ExplorePlan::TrialSubscription.create(actor: Account.current.users.first, from_plan: 11, trial_plan: 14, ends_at: Time.now.utc, status: 1)
  end

  describe '#perform' do
    it 'calls ExplorePlan::RollbackUpgradedTrialSubscription.initiate_rollback' do
      expect(ExplorePlan::RollbackUpgradedTrialSubscriptionWorker.new.perform({})).to be_a Mail::Message
    end
  end
end
