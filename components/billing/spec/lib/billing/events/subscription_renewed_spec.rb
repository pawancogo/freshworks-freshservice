# frozen_string_literal: true

require_relative '../../../spec_helper'
require 'spec_helper'

describe Billing::Events::SubscriptionRenewed do

  include Billing::Helper::EventsHelper

  let(:subscription_renewed) { Billing::Events::SubscriptionRenewed }

  before_all do
    @account.make_current
    @account.features.workflow_orchestration.create
  end

  it 'Integration Center' do
    key = 'USED_TRANSACTION_COUNT:' + @account.id.to_s + ':orchestration'
    plan = SubscriptionPlan.find_by(name: SubscriptionPlan::SUBSCRIPTION_PLANS[:enterprise])
    subscription = @account.subscription
    BaseRedis.set_key(key, 100)
    next_renewal = (Time.current + 60.days).to_i
    addon = Subscription::Addon.find_by(name: "Custom Roles")
    addon.name = 'Connector App Tasks'
    addon.save(validate: false)
    subscription.addons = [addon]
    subscription.save(validate: false)
    content = ubx_subscription_object({ current_term_end: next_renewal, cf_reseller: 'Yes', addons: [{id: "connector_app_tasks", quantity: 1, unit_price: 200}]}).merge(invoice_params(invoice: { line_items: 0 }))
    event = subscription_renewed.new(content, {type: :SUBSCRIPTION_RENEWED})
    event.pre_process
    event.execute
    expect(Billing::Handler::Addons::IntegrationCenter).to receive(:call).at_least(:once)
    event.post_process
    event.adhoc_event_callback
    addon = Subscription::Addon.find_by(name: Subscription::Addon::INTEGRATION_ADDON)
    addon.name = 'Custom Roles'
    addon.save(validate: false)
  end

  it 'Esignature' do
    subscription = @account.subscription
    next_renewal = (Time.current + 60.days).to_i
    addon = Subscription::Addon.find_by(name: "Custom Roles")
    addon.name = 'Esignature'
    addon.save(validate: false)
    subscription.addons = [addon]
    subscription.save(validate: false)
    content = ubx_subscription_object({ current_term_end: next_renewal, cf_reseller: 'Yes', addons: [{id: "esignature", quantity: 1, unit_price: 90}]}).merge(invoice_params(invoice: { line_items: 0 }))
    event = subscription_renewed.new(content, {type: :SUBSCRIPTION_RENEWED})
    event.pre_process
    event.execute
    expect(Billing::Handler::Addons::Esignature).to receive(:call).at_least(:once)
    event.post_process
    event.adhoc_event_callback
    addon = Subscription::Addon.find_by(name: Subscription::Addon::ESIGNATURE_ADDON)
    addon.name = 'Custom Roles'
    addon.save(validate: false)
  end
end
