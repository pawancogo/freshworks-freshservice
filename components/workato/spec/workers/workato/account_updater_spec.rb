# frozen_string_literal: true
require_relative '../../spec_helper'

describe Workato::AccountUpdater do

  def build_addon_config
    @account.addon_configurations.connector_app_config.first_or_initialize(
      non_recurring_addon: AddonConfigConstants::NON_RECURRING_ADDONS[:connector_app_tasks],
      auto_recharge_enabled: true,
      recharge_quantity: 3
    )
  end

  describe 'enqueue' do
    it 'should enqueue worker and increase job size renewal_period' do
      client = Workato::Client.new
      client.plan_update({renewal_period: 1})
      expect { described_class.enqueue }.to change(described_class.jobs, :size).by(1)
    end

    it 'should enqueue worker and increase job size frame_origin' do
      client = Workato::Client.new
      client.enqueue_tenant_update({frame_origin: 'test'})
      expect { described_class.enqueue }.to change(described_class.jobs, :size).by(1)
    end

  end

  describe '#calling account update worker' do
    it 'should call account update client service' do
      allow_any_instance_of(Workato::Client).to(receive(:find_tenant).and_return({id: 1, task_limit: 500}))
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 500, current_billing_period_end: (Time.zone.now + 1.day)})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({id: 1, plan_id: 'freshworks_monthly'})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1, quantity: 1})
    end

    it 'should call account update client service and not invoke post task exhaustion calls' do
      allow_any_instance_of(Workato::Client).to(receive(:find_tenant).and_return({id: 1, task_limit: 5000}))
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 5000 , task_count: 500, current_billing_period_end: (Time.zone.now + 1.day)})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({id: 1, plan_id: 'freshworks_monthly'})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1, quantity: 1})
    end

    it 'should call account update client service and not invoke post task exhaustion calls when quantity is not present' do
      allow_any_instance_of(Workato::Client).to(receive(:find_tenant).and_return({id: 1, task_limit: 500}))
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 500, current_billing_period_end: (Time.zone.now + 1.day)})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({id: 1, plan_id: 'freshworks_monthly'})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1})
    end

    it 'should call account update client service' do
      expect_any_instance_of(Workato::Client).to receive(:fetch_tenant).once.and_return({id: 1, origin_url: 'test'})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({id: 1})
      described_class.new.perform({ action: 'tenant_update', frame_origin: 'test' })
    end

    it 'should call account update client service when update_tenant_name is true' do
      expect_any_instance_of(Workato::Client).to receive(:fetch_tenant).once.and_return({id: 1, origin_url: 'test'})
      expect_any_instance_of(Workato::Client).to receive(:tenant_name).once
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({id: 1})
      described_class.new.perform({ action: 'tenant_update', frame_origin: 'test', update_tenant_name: true})
    end

    it 'should call account update client service and tenant not found' do
      expect_any_instance_of(Workato::Client).to receive(:fetch_tenant).once.and_return(nil)
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).never.and_return(nil)
      described_class.new.perform({ action: 'tenant_update', frame_origin: 'test' })
    end

    it 'should call plan update client service when tenant is not found' do
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 500 , task_count: 500, current_billing_period_end: (Time.zone.now + 1.day)})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({'message' => 'Not found'})
      described_class.new.perform({ action: 'plan_update', frame_origin: 'test' })
    end

    it 'should call account update client service and raise error' do
      expect_any_instance_of(Workato::Client).to receive(:fetch_tenant).once.and_return({id: 1, origin_url: 'test'})
      expect_any_instance_of(Workato::Client).to receive(:make_rest_call).once.and_return({error: 'validation failed'})
      expect { described_class.new.perform({ action: 'tenant_update' }) }.to raise_error(RuntimeError, 'Account Not Updated: Exception: validation failed')
    end

    it 'should call account update client service when auto-recharge is enabled and send success mail' do
      build_addon_config.save
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 5000 , task_count: 4500, current_billing_period_end: (Time.zone.now + 1.day), task_limit_adjustment: 0})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({id: 1, plan_id: 'freshworks_monthly', task_limit: 10000, task_count: 4500})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1, quantity: 2, one_time: true })
    end

    it 'should call account update client service when auto-recharge is enabled and send failure mail' do
      build_addon_config.save
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 5000 , task_count: 4500, current_billing_period_end: (Time.zone.now + 1.day), task_limit_adjustment: 0})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({id: 1, plan_id: 'freshworks_monthly', task_limit: 5000, task_count: 4500})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1, quantity: 2, one_time: true })
    end

    it 'should call account update client service for recurring addon update' do
      build_addon_config.save
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({task_limit: 10000 , task_count: 4500, current_billing_period_end: (Time.zone.now + 1.day), task_limit_adjustment: 2500})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.and_return({id: 1, plan_id: 'freshworks_monthly', task_limit: 10000, task_count: 4500, task_limit_adjustment: 2500})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1, quantity: 2, one_time: false })
    end

    it 'should call account update client service for recurring addon addition when plan is freshworks_trial without task_limit_adjustment' do
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({plan_id: 'freshworks_trial', task_limit: 3000 , task_count: 12, current_billing_period_end: (Time.zone.now + 1.day), task_limit_adjustment: 0})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.with(hash_including(custom_task_limit: 5000, task_limit_adjustment: 500)).and_return({id: 1, plan_id: 'freshworks_monthly'})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1, quantity: 1, one_time: false })
    end

    it 'should call account update client service for recurring addon addition when plan is freshworks_trial with task_limit_adjustment' do
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({plan_id: 'freshworks_trial', task_limit: 3000 , task_count: 12, current_billing_period_end: (Time.zone.now + 1.day), task_limit_adjustment: 2500})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.with(hash_including(custom_task_limit: 5000, task_limit_adjustment: 3000)).and_return({id: 1, plan_id: 'freshworks_monthly'})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1, quantity: 1, one_time: false })
    end

    it 'should call account update client service for recurring addon addition when plan is freshworks_monthly with task_limit_adjustment' do
      allow_any_instance_of(Workato::Client).to receive(:task_usage).and_return({plan_id: 'freshworks_monthly', task_limit: 3000 , task_count: 12, current_billing_period_end: (Time.zone.now + 1.day), task_limit_adjustment: 2500})
      expect_any_instance_of(Workato::Client).to receive(:update_tenant).once.with(hash_including(custom_task_limit: 5000, task_limit_adjustment: 2500)).and_return({id: 1, plan_id: 'freshworks_monthly'})
      described_class.new.perform({ action: 'plan_update', renewal_period: 1, quantity: 1, one_time: false })
    end
  end
end
