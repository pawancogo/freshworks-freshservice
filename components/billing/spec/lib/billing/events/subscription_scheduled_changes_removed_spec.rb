# frozen_string_literal: true

require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionScheduledChangesRemoved do

  let(:subscription_changes_removed) { Billing::Events::SubscriptionScheduledChangesRemoved }

  it 'should remove scheduled changes if present' do
    config_hash = { subscription_plan_id: 14, billing_cycle: 1, agent_limit: 1, asset_size: 0, requester_pm_total_licenses: 0, request_type: Ubx::Constants::SUBSCRIPTION_CHANGES }
    ::Config.scheduled_subscription&.destroy
    @account.create_subscription_change_request(config_hash)
    @account.subscription_changes_request.should be_present
    event = subscription_changes_removed.new(ubx_subscription_object, {})
    event.execute
    @account.reload.subscription_changes_request.should be_nil
  end

  it 'should send scheduled remove info to sandbox' do
    config_hash = { subscription_plan_id: 14, billing_cycle: 1, agent_limit: 1, asset_size: 0, requester_pm_total_licenses: 0, request_type: Ubx::Constants::SUBSCRIPTION_CHANGES }
    ::Config.scheduled_subscription&.destroy
    @account.create_subscription_change_request(config_hash)
    @account.subscription_changes_request.should be_present
    @account.subscription.addons = [Subscription::Addon.find_by(name: "Sandbox")]
    @account.subscription.save
    event = subscription_changes_removed.new(ubx_subscription_object, {type: :SUBSCRIPTION_SCHEDULED_CHANGES_REMOVED})
    expect(Billing::Handler::Addons::Sandbox).to receive(:call)
    event.execute
    event.adhoc_event_callback
  end

  it 'should not send scheduled remove info to sandbox if addon not present' do
    config_hash = { subscription_plan_id: 14, billing_cycle: 1, agent_limit: 1, asset_size: 0, requester_pm_total_licenses: 0, request_type: Ubx::Constants::SUBSCRIPTION_CHANGES }
    ::Config.scheduled_subscription&.destroy
    @account.create_subscription_change_request(config_hash)
    @account.subscription_changes_request.should be_present
    @account.subscription.addons = []
    @account.subscription.save
    event = subscription_changes_removed.new(ubx_subscription_object, {type: :SUBSCRIPTION_SCHEDULED_CHANGES_REMOVED})
    expect(Billing::Handler::Addons::Sandbox).not_to receive(:call)
    event.execute
    event.adhoc_event_callback
  end
end
