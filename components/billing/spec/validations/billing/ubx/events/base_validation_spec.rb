# frozen_string_literal: true
RSpec.describe Billing::Ubx::Events::BaseValidation do

  describe 'EssentialsValidation' do

    it 'should be valid if essentials in both cb in product' do
      params = { subscription: { plan_id: 'businessteampro_monthly' } }
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Subscription).to(receive(:plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]))
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be true
    end

    it 'should be valid if both CB and Prod is not in essentials' do
      params = { subscription: { plan_id: 'enterprise_monthly' } }
      ::Subscription::CloudTypes.set_current_as(:itsm)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be true
    end

    it 'should be invalid if CB is in other plan but prod is in essentials' do
      params = { subscription: { plan_id: 'enterprise_monthly' } }
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow(SubscriptionNotifier).to receive(:invalid_essentials_plan_change).and_call_original
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be true
    end

    it 'should not validate for other event type' do
      params = { subscription: { plan_id: 'enterprise_monthly' } }
      described_class.new(params, 'INVOICE_GENERATED').valid?.should be true
    end

    it 'should remove scheduled changes in CB if its not valid essentials change' do
      params = { subscription: { plan_id: 'enterprise_monthly' } }
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'businessteampro_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      ::Subscription::CloudTypes.set_current_as(:itsm)
      allow(SubscriptionNotifier).to receive(:invalid_essentials_plan_change).and_call_original
      described_class.new(params, 'SUBSCRIPTION_CHANGES_SCHEDULED').valid?.should be false
    end

    it 'should be valid the SUBSCRIPTION_CHANGED if new plan is enterprise' do
      params = { subscription: { plan_id: 'enterprise_monthly' } }
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'enterprise_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      ::Subscription::CloudTypes.set_current_as(:esm)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be true
    end

    it 'should be valid the SUBSCRIPTION_CHANGED if new plan is pro' do
      params = { subscription: { plan_id: 'pro_monthly' } }
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'pro_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      ::Subscription::CloudTypes.set_current_as(:esm)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be true
    end

    it 'should be valid the SUBSCRIPTION_CHANGED if new plan is starter' do
      params = { subscription: { plan_id: 'starter_monthly' } }
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'starter_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      ::Subscription::CloudTypes.set_current_as(:esm)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be true
    end

    it 'should be invalid the SUBSCRIPTION_CHANGED plan switch from itsm to esm' do
      params = { subscription: { plan_id: 'businessteampro_monthly' } }
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'starter_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      ::Subscription::CloudTypes.set_current_as(:itsm)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be false
    end
  end

  describe 'MSPsValidation' do

    it 'should be invalid the SUBSCRIPTION_CHANGED plan switch from itsm to msps' do
      params = { subscription: { plan_id: 'core_monthly' } }
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'starter_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be false
    end

    it 'should be valid the SUBSCRIPTION_CHANGED if new plan is pro' do
      params = { subscription: { plan_id: 'pro_monthly' } }
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'pro_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be true
    end

    it 'should be valid the SUBSCRIPTION_CHANGED if new plan is starter' do
      params = { subscription: { plan_id: 'starter_monthly' } }
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'starter_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be true
    end

    it 'should be invalid the SUBSCRIPTION_CHANGED plan switch from msps to itsm' do
      params = { subscription: { plan_id: 'pro_monthly' } }
      @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:core]
      @account.subscription.save(validate: false)
      allow(Billing::Service::SubscriptionService).to receive(:retrieve_scheduled_changes).and_return({ plan_id: 'starter_monthly', plan_quantity: 5 })
      allow_any_instance_of(Billing::UbxWrapper).to receive(:perform).and_return(true)
      described_class.new(params, 'SUBSCRIPTION_CHANGED').valid?.should be false
    ensure
      @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      @account.subscription.save(validate: false)
    end

  end
end
