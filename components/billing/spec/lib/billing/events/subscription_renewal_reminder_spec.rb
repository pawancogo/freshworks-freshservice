# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Billing::Events::SubscriptionRenewalReminder do
  include UsersHelper

  before_all do
    @account = Account.first.make_current
  end

  def create_config_hash
    agent_limit = 4
    @scheduled_changes = ubx_subscription_object({ plan_quantity: agent_limit }).deep_symbolize_keys.dig(:subscription)
    @config = Ubx::Constants::SUBSCRIPTION_CONFIG_ATTRS.each_with_object({}) do |(key, class_name), hash|
      hash[key] = Billing::Handler::Entities.const_get(class_name, false).send(key, @scheduled_changes)
    end
    @config[:request_type] = Ubx::Constants::SUBSCRIPTION_CHANGES
  end

  it "should send renewal remainder" do
    create_config_hash
    @account.create_subscription_change_request(@config)
    content = ubx_subscription_object
    type = "subscription_renewal_reminder"
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    response = event_handler.execute
    response.should be_present
  end

  it "should not send renewal remainder" do
    create_config_hash
    @config[:request_type] = Ubx::Constants::SUB_CHANGES_SCHEDULED_REMOVED
    @account.create_subscription_change_request(@config)
    content = ubx_subscription_object
    type = "subscription_renewal_reminder"
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    response = event_handler.execute
    response.should be_nil
  end

end
