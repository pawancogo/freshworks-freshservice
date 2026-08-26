# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Trial::AddonsDelegator do
  let(:subscription_addon_id) { Subscription::Addon.find_by(name: 'Business Agents').id }
  let(:addons_params) { { addons: [{ id: 'business_agents', quantity: 10, subscription_addon_id: subscription_addon_id }] } }
  let(:cancel_params) { { addons: [{ id: 'business_agents'}]} }

  before_all do
    @account.features.send(:business_agent_addon_trial).create
  end

  before(:each) do
    @account.subscription_trials.delete_all
    @account.clear_addons_from_cache
  end

  describe 'Delegator validation' do
    context '#create_addon_validation' do
      it 'should raise an error when Addon is already active' do
        allow(Billing::Handler::Entities::BusinessAgent).to receive(:eligible_for_trial_addon?).and_return(true)
        subscription = @account.subscription
        subscription.addons = [Subscription::Addon.find_by(name: 'Business Agents')]
        subscription.save(validate: false)
        @account.subscription.reload
        addons_delegator = described_class.new(addons_params)
        expect(addons_delegator.valid?(:create)).to be_falsey
        expect(addons_delegator.errors).to include("addon_already_active_#{addons_params[:addons][0][:id]}")
      ensure
        Subscription::AddonMapping.where(account_id: @account.id).delete_all
        @account.subscription.reload
      end

      it 'should raise an error when non supported plan is provided' do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter])
        addons_delegator = described_class.new(addons_params)
        expect(addons_delegator.valid?(:create)).to be_falsey
        expect(addons_delegator.errors).to include("addon_not_supported_#{addons_params[:addons][0][:id]}")
      end

      it 'should raise error for msp enabled account' do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro])
        allow_any_instance_of(Account).to receive(:msp_account?).and_return(true)
        addons_delegator = described_class.new(addons_params)
        expect(addons_delegator.valid?(:create)).to be_falsey
        expect(addons_delegator.errors).to include("addon_not_supported_#{addons_params[:addons][0][:id]}")
      end

      it 'should check eligible_for_trial_addon? without msp account' do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro])
        allow_any_instance_of(Account).to receive(:msp_account?).and_return(false)
        addons_delegator = described_class.new(addons_params)
        expect(addons_delegator.valid?(:create)).to eq(true)
      end
    end

    context '#cancel_addon_validation' do
      it 'should raise error if business agent addon trial is already active' do
        @account.subscription_trials.delete_all
        create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
        addons_delegator = described_class.new(cancel_params)
        expect(addons_delegator.valid?(:cancel)).to be_falsey
        expect(addons_delegator.errors).to include("addon_not_active_#{cancel_params[:addons][0][:id]}")
      end
    end
  end
end
