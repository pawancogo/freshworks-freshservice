# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Billing::Events::InvoiceUpdated do

  before(:each) do
    @account.make_current
    @account.account_additional_settings.update(additional_settings: {})
  end

  it "should enable payment banner when invoice is due" do
    type = "invoice_updated"
    invoice_due_date = (Time.current.to_i + 3.days).to_i
    subscription = @account.subscription
    content = invoice_params({ invoice: { due_date: invoice_due_date}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    @account.account_additional_settings_from_cache.additional_settings[:pmt_banner_enabled].should eql true
    @account.account_additional_settings_from_cache.additional_settings[:auto_collection].should eql "on"
    @account.account_additional_settings_from_cache.additional_settings[:invoice_due_date].should eql invoice_due_date
  end

  it "should disable payment banner when invoice is paid" do
    type = "invoice_updated"
    subscription = @account.subscription
    @account.account_additional_settings.update(additional_settings: { pmt_banner_enabled: true, auto_collection: "on"})
    content = invoice_params({ invoice: { status: "paid", auto_collection: "on"}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    @account.account_additional_settings_from_cache.additional_settings[:pmt_banner_enabled].should eql nil
  end

  it "should skip payment when recurring is false" do
    type = "invoice_updated"
    subscription = @account.subscription
    content = invoice_params({ invoice: { recurring: false}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    @account.account_additional_settings_from_cache.additional_settings[:pmt_banner_enabled].should eql nil
  end

end
