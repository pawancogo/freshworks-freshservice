# frozen_string_literal: true
RSpec.describe Trial::ServiceObjects::Subscription do
  include Trial::Helper::SubscriptionsHelper

  context 'Trial Addons Activation and cancel' do
    let(:addons_params) { [{ id: 'business_agents', quantity: 10 }] }
    let(:ba_addon_mapping_id) { Subscription::Addon.find_by(name: 'Business Agents').id }

    it 'should create business agent addon' do
      @account.subscription_trials.delete_all
      addon_obj = described_class.new(entity_ids: [ba_addon_mapping_id], entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon]).activate
      expect(addon_obj).to include(ba_addon_mapping_id)
      expect(Account.current.subscription_trials.exists?(entity_id: ba_addon_mapping_id, status: Trial::Constants::TRIAL_STATUSES[:active])).to eq(true)
    end

    it 'should update business agent addon' do
      @account.subscription_trials.delete_all
      SubscriptionTrial.new.create_trial(ba_addon_mapping_id, Trial::Constants::ENTITY_TYPE[:trial_addon])
      described_class.new(entity_ids: [ba_addon_mapping_id], entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon]).update
      expect(@account.reload.subscription_trials.find_by(entity_id: ba_addon_mapping_id).expired?).to eq(true)
    end
  end

  describe '#extend_trial' do
    let(:days_count) { 7 }
    let(:ba_addon_mapping_id) { Subscription::Addon.find_by(name: 'Business Agents').id }

    before(:each) do
      SubscriptionTrial.new.create_trial(ba_addon_mapping_id, Trial::Constants::ENTITY_TYPE[:trial_addon])
    end

    it 'should extend trial and enqueue subscription trial job' do
      prev_subscription_ends_at = @account.subscription_trials.last.days_left_till_trial_end
      Trial::ServiceObjects::Subscription.new(entity_ids: [ba_addon_mapping_id], entity_type: Trial::Constants::ENTITY_TYPE[:trial_addon]).extend(days_count)
      expect(@account.subscription_trials.last.days_left_till_trial_end).to eq(prev_subscription_ends_at + days_count)
      expect(@account.subscription_trials.last.status).to eq(Trial::Constants::TRIAL_STATUSES[:active])
      expect('rollback_subscription_trials').to(eq(Scheduler::KairosScheduler.jobs.first['args'].first['webhook_params']['to_invoke']))
      expect('subscription_trials_notification').to(eq(Scheduler::KairosScheduler.jobs.second['args'].first['webhook_params']['to_invoke']))
      expect('deque_job').to(eq(Scheduler::KairosScheduler.jobs.third['args'].first['method']))
      expect('deque_job').to(eq(Scheduler::KairosScheduler.jobs.fourth['args'].first['method']))
    end
  end
end
