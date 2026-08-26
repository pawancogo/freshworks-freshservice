# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ExplorePlan::RollbackUpgradedTrialSubscription do
  include Itil::SubscriptionsHelper

  describe 'rollback trial subscription data execution' do
    before(:each) do
      @trial_subscription = ExplorePlan::TrialSubscription.create(actor: Account.current.users.first, from_plan: 11, trial_plan: 14, ends_at: Time.now.utc, status: 1)
    end
    it 'should rollback trial subscription data' do
      enterprise_feature_list = Account::PLANS_AND_FEATURES[:enterprise][:features].dup
      @account.add_features(enterprise_feature_list)
      features_before_rollback_trial = @account.features.count
      ExplorePlan::RollbackUpgradedTrialSubscription.new.initiate_rollback
      @trial_subscription.reload
      features_after_rollback_trial = @account.features.count
      expect(features_after_rollback_trial).not_to eq(features_before_rollback_trial)
      expect(@trial_subscription.status).to eq(ExplorePlan::TrialSubscription::TRIAL_STATUSES[:inactive])
    end
  end

  describe 'SubscriptionsHelper method - #handle_ola_sla_diff' do
    it 'removes customer_slas if customer_olas is included' do
      diff_features = [:customer_olas, :customer_slas]
      handle_ola_sla_diff(diff_features)
      expect(diff_features).to_not include(:customer_slas)
      expect(diff_features).to include(:customer_olas)
    end

    it 'removes customer_olas if customer_olas is not included' do
      diff_features = [:customer_slas]
      handle_ola_sla_diff(diff_features)
      expect(diff_features).to_not include(:customer_olas)
      expect(diff_features).to include(:customer_slas)
    end

    it 'does not modify the array if neither feature is present' do
      diff_features = [:some_other_feature]
      handle_ola_sla_diff(diff_features)
      expect(diff_features).to include(:some_other_feature)
    end
  end

  describe 'SubscriptionsHelper method - #get_plan_key' do
    it 'when plan is enterprise'do
      plan = SubscriptionPlan.find_by(name: 'Enterprise')
      allow(plan).to receive(:display_name).and_return('enterprise')
      expect(get_plan_key(plan)).to eq('enterprise_details')
    end

    context 'when plan is growth and access_analytics? is true' do
      plan = SubscriptionPlan.find_by(name: 'Growth')

      before do
        allow(plan).to receive(:display_name).and_return('Growth')
        allow(current_account).to receive(:access_analytics?).and_return(true)
      end

      it 'returns "growth_reports_details"' do
        expect(get_plan_key(plan)).to eq('growth_reports_details_new')
      end
    end

    context 'when plan is growth and access_analytics? is false' do
      plan = SubscriptionPlan.find_by(name: 'Growth')
      before do
        allow(plan).to receive(:display_name).and_return('Growth')
        allow(current_account).to receive(:access_analytics?).and_return(false)
      end

      it 'returns "growth_details_new"' do
        expect(get_plan_key(plan)).to eq('growth_details_new')
      end
    end
  end
end
