# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ProcessPlanMismatchReport do

  context '#perform mismatch report' do
    it 'should send mail for mismatch report' do
      @account.make_current
      subscription = @account.subscription
      subscription.state = 'active'
      subscription.save(validate: false)
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_return({ subscription: { billing_period: 1, billing_period_unit: 'month', next_billing_at: 1749020400, currency_code: 'USD', id: '845215386586526888', plan_quantity: 10, plan_id: 'core_monthly', status: 'in_trial', } })
      expect(described_class.new.perform({ account_id: @account.id})).to be_truthy
      subscription.agent_limit = 10
      subscription.save(validate: false)
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_return({ subscription: { billing_period: 1, billing_period_unit: 'month', next_billing_at: 1749020400, currency_code: 'USD', id: '845215386586526888', plan_quantity: 10, plan_id: 'enterprise_monthly', status: 'in_trial', } })
      expect(described_class.new.perform({ account_id: @account.id})).to be_truthy
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_subscription).and_raise(Exception)
      expect_any_instance_of(ProcessPlanMismatchReport).to receive(:construct_csv_response_list).at_least(:once)
      expect(described_class.new.perform({ account_id: @account.id})).to be_truthy
    end
  end
end
