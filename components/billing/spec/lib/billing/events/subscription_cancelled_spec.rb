# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionCancelled do
  include UsersHelper

  let(:subscription_cancelled) { Billing::Events::SubscriptionCancelled }

  before_all do
    @account = Account.first
    @account.features.workflow_orchestration.create
    @account.features.fr_project.create
  end

  before(:each) do
    @account.make_current
  end

  it "should cancel subscription" do
    @account.subscription.state = "active"
    @account.subscription.sneaky_save_and_clear_cache
    plan_name = "enterprise"
    plan = SubscriptionPlan.find_by(name: plan_name)
    content = ubx_subscription_object({ status: "cancelled" })
    event_handler = subscription_cancelled.new(content, {})
    event_handler.pre_process
    event_handler.execute
    @account.subscription.state.should eql "suspended"
    @account.subscription.subscription_plan_id.should eql plan.id
  end

  it "should do post execution functions" do
    @account.subscription.state = "active"
    @account.subscription.sneaky_save_and_clear_cache
    ExplorePlan::TrialSubscription.create(actor: Account.current.users.first, from_plan: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.invert['Starter'], trial_plan: SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.invert['Enterprise'], ends_at: Time.now.utc, status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active])
    content = ubx_subscription_object({ status: "cancelled" })
    event_handler = subscription_cancelled.new(content, {})
    event_handler.pre_process
    event_handler.execute
    stub_request(:post, "#{AppConfig['freshservice_churn'][Rails.env]['portal_url']}#{AccountCancelMethods::FD_TICKETS_URL}").with(body: /.*/,
                   headers: {'Accept' => 'application/json', 'Authorization' => /.*/, 'User-Agent' => 'Freshdesk'}).to_return(status: 201, body: {}.to_json, headers: {})
    event_handler.post_process
    expect(@account.active_trial_subscription.status).to eq(ExplorePlan::TrialSubscription::TRIAL_STATUSES[:inactive])
  end

end
