# frozen_string_literal: true
require_relative '../../../spec_helper'

describe Billing::Events::InvoiceDeleted do

  before(:each) do
    @account.make_current
    @account.account_additional_settings.update(additional_settings: {})
  end

  it "should disable payment banner when invoice is deleted" do
    type = "invoice_deleted"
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

  it "skip disable payment banner when invoice is deleted and payment banner not enabled" do
    type = "invoice_deleted"
    subscription = @account.subscription
    content = invoice_params({ invoice: { status: "paid", auto_collection: "on"}})
    url = "https://int.ubx.freshworks360.io/subscriptions/#{subscription.ubx_subscription_id}"
    stub_request(:get, url).to_return(status: 200, body: ubx_subscription_object.to_json)
    event_handler = Billing::Events.const_get(type.camelize).new(content, {})
    event_handler.pre_process
    event_handler.execute
    @account.account_additional_settings_from_cache.additional_settings[:pmt_banner_enabled].should eql nil
  end

end
