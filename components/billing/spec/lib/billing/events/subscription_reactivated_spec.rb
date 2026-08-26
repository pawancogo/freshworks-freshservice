# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionReactivated do
  include UsersHelper
  before_all do
    @account = Account.first
    @account.features.workflow_orchestration.create
    @account.features.fr_project.create
  end

  before(:each) do
    @account.make_current
  end

  it "should reactivate subscription" do
    @account.subscription.state = "suspended"
    @account.subscription.sneaky_save_and_clear_cache
    plan_name = "enterprise"
    plan = SubscriptionPlan.find_by(name: plan_name)
    type = "subscription_reactivated"
    content = ubx_subscription_object({ status: "in_trial" })
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    @account.subscription.state.should eql "trial"
    @account.subscription.subscription_plan_id.should eql plan.id
  end

  it 'should not trigger validation on subscription save' do
    @account.subscription.state = "cancelled"
    @account.subscription.sneaky_save_and_clear_cache
    type = "subscription_reactivated"
    content = ubx_subscription_object({ status: "active" })
    expect_any_instance_of(Itil::ItilSubscription).not_to receive(:total_assets)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    event_handler.post_process
  end

end
