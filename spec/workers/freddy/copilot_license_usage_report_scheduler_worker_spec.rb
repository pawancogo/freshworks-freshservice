# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Freddy::CopilotLicenseUsageReportSchedulerWorker, type: :worker do
  setup :activate_authlogic

  it { is_expected.to be_processed_in :freddy_copilot_metrics }

  let(:worker) { described_class.new }
  let(:current_month) { Time.current.strftime('%Y-%m') }
  let(:stats_key) { Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: @account.id } }
  describe '#perform' do
    before do
      @account.reload.make_current
      allow(Rails.logger).to receive(:info)
    end

    context 'when processing accounts (feature enabled for all)' do
      it 'proceeds with processing accounts' do
        account_relation = double('ActiveRecord::Relation')
        allow(Sharding).to receive(:execute_on_all_shards).and_yield
        allow(worker).to receive(:eligible_accounts).and_return(account_relation)
        allow(account_relation).to receive(:find_each)

        expect(Rails.logger).to receive(:info).with(/Starting scheduler for month=#{current_month}/)
        expect(Rails.logger).to receive(:info).with(/Completed scheduler for month=#{current_month}/)

        worker.perform
      end
    end

    context 'when account is eligible for report' do
      before do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({
          'total_assisted_tickets' => '100',
          'time_saved_hours' => '10.5'
        })
      end

      it 'logs start and completion messages' do
        account_relation = double('ActiveRecord::Relation')
        allow(Sharding).to receive(:execute_on_all_shards).and_yield
        allow(worker).to receive(:eligible_accounts).and_return(account_relation)
        allow(account_relation).to receive(:find_each)

        expect(Rails.logger).to receive(:info).with(/Starting scheduler for month=#{current_month}/)
        expect(Rails.logger).to receive(:info).with(/Completed scheduler for month=#{current_month}/)

        worker.perform
      end

      it 'enqueues email worker for eligible accounts with metrics' do
        account_relation = double('ActiveRecord::Relation')
        allow(Sharding).to receive(:execute_on_all_shards).and_yield
        allow(worker).to receive(:eligible_accounts).and_return(account_relation)
        allow(account_relation).to receive(:find_each).and_yield(@account)

        expect(SidekiqWorker).to receive(:enqueue).with(
          Freddy::CopilotLicenseUsageReportEmailWorker,
          { current_account_id: @account.id }
        )

        worker.perform
      end
    end

    context 'when account is not eligible for report' do
      let(:account_relation) { double('ActiveRecord::Relation') }

      before do
        allow(Sharding).to receive(:execute_on_all_shards).and_yield
        allow(worker).to receive(:eligible_accounts).and_return(account_relation)
        allow(account_relation).to receive(:find_each).and_yield(@account)
      end

      it 'does not enqueue email worker when freddy_copilot_addon is not enabled' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)

        expect(SidekiqWorker).not_to receive(:enqueue)

        worker.perform
      end

      it 'does not enqueue email worker when subscription is not active' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:active?).and_return(false)

        expect(SidekiqWorker).not_to receive(:enqueue)

        worker.perform
      end
    end

    context 'when metrics are not present in Redis' do
      let(:account_relation) { double('ActiveRecord::Relation') }

      before do
        allow(Sharding).to receive(:execute_on_all_shards).and_yield
        allow(worker).to receive(:eligible_accounts).and_return(account_relation)
        allow(account_relation).to receive(:find_each).and_yield(@account)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      end

      it 'does not enqueue email worker when no metrics exist' do
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({})

        expect(SidekiqWorker).not_to receive(:enqueue)

        worker.perform
      end

      it 'does not enqueue email worker when metrics are not present' do
        allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return(nil)

        expect(SidekiqWorker).not_to receive(:enqueue)

        worker.perform
      end
    end
  end

  describe '#metrics_present?' do
    before do
      @account.reload.make_current
    end

    it 'returns true when metrics exist' do
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({
        'total_assisted_tickets' => '100',
        'time_saved_hours' => '10.5'
      })

      result = worker.send(:metrics_present?, @account)
      expect(result).to be true
    end

    it 'returns false when metrics do not exist (empty hash)' do
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return({})

      result = worker.send(:metrics_present?, @account)

      expect(result).to be false
    end

    it 'returns false when metrics are nil' do
      allow(BaseRedis).to receive(:get_full_hash).with(stats_key).and_return(nil)

      result = worker.send(:metrics_present?, @account)

      expect(result).to be false
    end
  end

  describe '#eligible_for_report?' do
    before do
      @account.reload.make_current
    end

    it 'returns true when account has copilot addon and active subscription' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)

      result = worker.send(:eligible_for_report?, @account)

      expect(result).to be true
    end

    it 'returns false when account does not have copilot addon' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)

      result = worker.send(:eligible_for_report?, @account)

      expect(result).to be false
    end

    it 'returns false when subscription is not active' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:active?).and_return(false)

      result = worker.send(:eligible_for_report?, @account)

      expect(result).to be false
    end
  end

  describe '#eligible_accounts' do
    it 'queries accounts with pro or enterprise plans and active/trial subscriptions' do
      plan_ids = [
        SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro],
        SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      ]

      account_relation = double('ActiveRecord::Relation')
      allow(Account).to receive(:joins).with(:subscription).and_return(account_relation)
      allow(account_relation).to receive(:where).with("subscriptions.state IN ('trial', 'active')").and_return(account_relation)
      allow(account_relation).to receive(:where).with('subscriptions.subscription_plan_id IN (?)', plan_ids).and_return(account_relation)

      result = worker.send(:eligible_accounts, plan_ids)

      expect(result).to eq(account_relation)
    end
  end
end


